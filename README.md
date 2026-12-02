# terraform-vsphere-vm

Creates Linux and Windows VMs on VMware vSphere by cloning templates. **VM creation only: no domain join, no Ansible.**
Windows VMs boot into a WORKGROUP. Built to run from Jenkins (agent label `njdc-windows`) with the code in GitHub.

## Layout
    modules/vsphere-vm/          builds ONE VM (clone, sysprep/customize, disks, NICs)
    environments/{dev,test,prod}/
        backend.tf               state backend: local folder on the Jenkins agent now, S3 later
        providers.tf, main.tf    vSphere connection, for_each over var.vms -> module
        variables.tf             env defaults + the vms map type
        terraform.tfvars         env defaults (vCenter, cluster, datastore, network, templates). No secrets.
        vms.auto.tfvars          THE FILE YOU EDIT: one entry per VM
    scripts/find-free-ip.ps1     finds free static IPs for an env
    Jenkinsfile                  the pipeline
    secrets.env.example          for running by hand only (git-ignored copy)

## Add a VM
Add an entry to `environments/<env>/vms.auto.tfvars` (static IP: `networks = [{ ipv4_address = "10.10.10.45" }]`), commit, open a PR, run the Jenkins job.
Find a free IP: `powershell -ExecutionPolicy Bypass -File .\scripts\find-free-ip.ps1 -Env dev` (ping, ARP, DNS and tfvars check; always confirm with IPAM / network team).

## Before the first push to GitHub
1. Edit each `environments/<env>/terraform.tfvars` (vCenter datacenter, cluster, datastore, network, templates, gateway, DNS).
2. State is kept in `C:\terraform-state\<env>\` on the Jenkins agent (`STATE_ROOT` in the Jenkinsfile), outside the wiped workspace. See "State storage" below.
3. Run `terraform -chdir=environments/dev init` once locally and commit the generated `.terraform.lock.hcl`.
4. Never commit secrets. `.gitignore` already excludes state, plans and `secrets.*`.

## Jenkins setup
**Prerequisites:** agent labelled `njdc-windows` with `terraform.exe` in PATH; agent can reach vCenter (443); plugins: Pipeline, Git/GitHub Branch Source, Credentials Binding, Timestamper.

**Credentials to add** (Manage Jenkins > Credentials > Global)

| ID | Kind | Contents | Used by |
|---|---|---|---|
| `github-creds` | Username with password (GitHub username + personal access token with `repo` read), or SSH key, or GitHub App | read access to this repo | the job's Branch Source (private repo only) |
| `vsphere-creds` | Username with password | vCenter service account that may clone VMs | Terraform provider (`TF_VAR_vsphere_user/password`) |
| `windows-local-admin` | Secret text | local Administrator password to set on new Windows VMs | `TF_VAR_windows_admin_password` (create it even if you only build Linux; any placeholder value works then) |

No state credential is needed while state is local. No domain-join, Ansible or SSH credentials are needed.

**Job:** New Item > Multibranch Pipeline > Branch Sources > GitHub (or Git) > repository URL + `github-creds` > Build Configuration: by Jenkinsfile, Script Path `Jenkinsfile` > save. Add a GitHub webhook (`<jenkins-url>/github-webhook/`) or enable periodic scan. Open your branch > **Build with Parameters**.

## State storage (now: agent folder, later: S3)
Jenkins' credential store cannot hold Terraform state: credentials are read-only inside a build, and the state changes on every apply, so it would go stale. Instead the Jenkinsfile keeps state in a folder on the agent:

- `C:\terraform-state\<env>\terraform.tfstate` (change `STATE_ROOT` for another drive or a shared UNC path such as `\\fileserver\tfstate`).
- A dated copy is saved to `...\<env>\backups\terraform.tfstate.<build number>` before every apply/destroy.
- **The label must resolve to one agent**, or `STATE_ROOT` must be a share every agent can reach. Otherwise each agent gets its own state and Terraform tries to create the VMs again.
- Restrict the folder (NTFS permissions) to the Jenkins service account and admins: the state contains the Windows admin password. Include it in your normal server backup.
- The local backend uses a file lock, so two builds cannot write at once (the second fails with a lock error).
- Do not archive the state file as a Jenkins artifact or commit it to GitHub: anyone with read access would see the secrets.
- Manual runs must use the same file: `terraform -chdir=environments/dev init -backend-config="path=C:/terraform-state/dev/terraform.tfstate"`.

### Moving to S3 later
1. Stop all builds. In each `environments/<env>/backend.tf` replace `backend "local" {}` with the S3 block (already in the file as a comment) and set bucket/region.
2. Add the Jenkins credential `tfstate-s3` (Username with password: access key / secret key) and un-comment its line in `withTfSecrets`.
3. In the Jenkinsfile remove the `-backend-config="path=..."` argument from the `init` step.
4. Migrate once, in a checkout on a machine that can read the old state file and has the S3 credentials in its environment:
   first run the old init (`terraform -chdir=environments/dev init -backend-config="path=C:/terraform-state/dev/terraform.tfstate"`) using the OLD `backend.tf`, then switch `backend.tf` to S3 and run `terraform -chdir=environments/dev init -migrate-state`, answering `yes` to copy the state to S3. Repeat for test and prod.
5. Run a `plan`: it must show no changes. Then delete the local state folder.

## Pipeline behaviour
| Stage | What it does |
|---|---|
| Guard | Outside `dev`, apply/destroy are allowed only from branch `main` (`APPLY_BRANCH`). Feature branches can always `plan`. |
| Init and validate | `terraform fmt -check`, `init`, `validate` |
| Plan | `terraform plan -out=tfplan`, archives readable `plan.txt` (the binary plan is never archived) |
| Approval | Manual approval for apply/destroy (always for prod and destroy; `SKIP_APPROVAL` only for dev/test apply) |
| Apply / Result | `terraform apply tfplan`, archives `vms-output.json` (ip, uuid, cpu, memory) |

Typical flow: feature branch > edit `vms.auto.tfvars` > `ACTION=plan` > PR > merge to `main` > `ACTION=apply` > approve.

## Security notes
- vSphere and Windows admin credentials exist only as masked Jenkins credentials; `tfplan` is deleted after every run.
- The Windows local admin password ends up in the Terraform state (sysprep requires it). Keep the state bucket private and encrypted.
- Limit who can run the job and who `APPROVERS` may be, especially for prod. With S3 later, enable `use_lockfile = true` (Terraform >= 1.10) so two builds cannot apply at once.

## Running by hand
    source secrets.env
    terraform -chdir=environments/dev init -backend-config="path=C:/terraform-state/dev/terraform.tfstate"
    terraform -chdir=environments/dev plan -out=tfplan
    terraform -chdir=environments/dev apply tfplan
