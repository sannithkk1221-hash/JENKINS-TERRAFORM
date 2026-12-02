// VM creation only (no domain join). Runs on the Windows agent labelled njdc-windows.
// Jenkins job type: Multibranch Pipeline (source: your GitHub repo). Repo root = this folder.
//
// Agent needs: terraform.exe in PATH, network access to vCenter (443) and the state backend.
// Jenkins credentials used (IDs are set in the environment block / withTfSecrets below):
//   vsphere-creds        Username with password   vCenter login
//   windows-local-admin  Secret text              local Administrator password for new Windows VMs
//   State is kept in a local folder on the agent for now (STATE_ROOT). Move to S3 later, see README.
//   (the GitHub credential is configured on the Multibranch job's Branch Source, not here)

pipeline {
  agent { label 'njdc-windows' }

  options {
    disableConcurrentBuilds()
    timeout(time: 60, unit: 'MINUTES')
    timestamps()
    buildDiscarder(logRotator(numToKeepStr: '30'))
  }

  parameters {
    choice(name: 'TARGET_ENV', choices: ['dev', 'test', 'prod'], description: 'Environment folder under environments/')
    choice(name: 'ACTION', choices: ['plan', 'apply', 'destroy'], description: 'plan = review only. apply/destroy ask for approval.')
    booleanParam(name: 'SKIP_APPROVAL', defaultValue: false, description: 'Skip manual approval (never honoured for prod or destroy)')
  }

  environment {
    TF_IN_AUTOMATION = 'true'
    TF_INPUT         = '0'
    TF_CLI_ARGS      = '-no-color'
    TF_DIR           = "environments\\${params.TARGET_ENV}"
    STATE_ROOT       = 'C:\\terraform-state'   // local state folder on the agent (or a shared UNC path if several agents share the label)
    APPLY_BRANCH     = 'main'   // apply/destroy outside dev only from this branch; other branches can plan only
    APPROVERS        = ''       // Jenkins user/group allowed to approve; empty = any authorised user
  }

  stages {
    stage('Checkout') {
      steps { checkout scm }
    }

    stage('Guard') {
      steps {
        script {
          boolean onApplyBranch = (env.BRANCH_NAME == null) || (env.BRANCH_NAME == env.APPLY_BRANCH)
          if (params.ACTION != 'plan' && params.TARGET_ENV != 'dev' && !onApplyBranch) {
            error("ACTION=${params.ACTION} on ${params.TARGET_ENV} is only allowed from branch ${env.APPLY_BRANCH} (this build: ${env.BRANCH_NAME}). Use ACTION=plan, or merge first.")
          }
        }
        bat 'terraform version'
      }
    }

    stage('Init and validate') {
      steps {
        withTfSecrets {
          bat 'terraform fmt -check -recursive'
          bat 'if not exist "%STATE_ROOT%\\%TARGET_ENV%\\backups" mkdir "%STATE_ROOT%\\%TARGET_ENV%\\backups"'
          bat 'terraform -chdir=%TF_DIR% init -backend-config="path=%STATE_ROOT%\\%TARGET_ENV%\\terraform.tfstate"'
          bat 'terraform -chdir=%TF_DIR% validate'
        }
      }
    }

    stage('Plan') {
      steps {
        withTfSecrets {
          script {
            def destroyFlag = (params.ACTION == 'destroy') ? '-destroy' : ''
            bat "terraform -chdir=%TF_DIR% plan ${destroyFlag} -out=tfplan"
          }
          bat 'terraform -chdir=%TF_DIR% show tfplan > plan.txt'
        }
        // tfplan can contain variable values, so only the readable plan.txt is archived.
        archiveArtifacts artifacts: 'plan.txt', fingerprint: true
      }
    }

    stage('Approval') {
      when { expression { params.ACTION != 'plan' } }
      steps {
        script {
          if (params.ACTION == 'destroy' || params.TARGET_ENV == 'prod' || !params.SKIP_APPROVAL) {
            input message: "Run ${params.ACTION} on ${params.TARGET_ENV}? Review plan.txt in the build artifacts.",
                  ok: 'Run it', submitter: env.APPROVERS ?: ''
          }
        }
      }
    }

    stage('Apply') {
      when { expression { params.ACTION != 'plan' } }
      steps {
        // dated copy of the state before every apply/destroy
        bat 'if exist "%STATE_ROOT%\\%TARGET_ENV%\\terraform.tfstate" copy /y "%STATE_ROOT%\\%TARGET_ENV%\\terraform.tfstate" "%STATE_ROOT%\\%TARGET_ENV%\\backups\\terraform.tfstate.%BUILD_NUMBER%" >nul'
        withTfSecrets {
          bat 'terraform -chdir=%TF_DIR% apply tfplan'
        }
      }
    }

    stage('Result') {
      when { expression { params.ACTION == 'apply' } }
      steps {
        withTfSecrets {
          bat 'terraform -chdir=%TF_DIR% output -json vms > vms-output.json'
        }
        archiveArtifacts artifacts: 'vms-output.json', fingerprint: true
      }
    }
  }

  post {
    always {
      bat 'if exist %TF_DIR%\\tfplan del /q %TF_DIR%\\tfplan'
    }
  }
}

// Binds secrets as masked environment variables for the enclosed steps only.
// Only single-quoted bat commands reference them, so Groovy never interpolates a secret.
def withTfSecrets(Closure body) {
  withCredentials([
    usernamePassword(credentialsId: 'vsphere-creds', usernameVariable: 'TF_VAR_vsphere_user', passwordVariable: 'TF_VAR_vsphere_password'),
    string(credentialsId: 'windows-local-admin', variable: 'TF_VAR_windows_admin_password')
    // later, with S3 state, add: usernamePassword(credentialsId: 'tfstate-s3', usernameVariable: 'AWS_ACCESS_KEY_ID', passwordVariable: 'AWS_SECRET_ACCESS_KEY')
  ]) {
    body()
  }
}
