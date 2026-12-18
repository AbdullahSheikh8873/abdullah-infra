// D4.1 Terraform pipeline. AWS access comes from the DevOps EC2 instance role (no keys).
// Credentials needed (names only): db-password (Secret text, becomes TF_VAR_db_password)
pipeline {
    agent any
    options { timestamps() }

    parameters {
        booleanParam(name: 'DESTROY', defaultValue: false,
                     description: 'Tick to DESTROY the DEV environment (asks for approval first)')
    }

    environment {
        AWS_DEFAULT_REGION = 'ap-southeast-1'
        TF_IN_AUTOMATION   = '1'
        TF_DIR             = 'envs/dev'
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Format and validate') {
            steps {
                sh 'terraform fmt -check -recursive'
                dir(env.TF_DIR) {
                    sh 'terraform init -backend=false -input=false'
                    sh 'terraform validate'
                }
            }
        }

        stage('Init (S3 backend)') {
            steps {
                dir(env.TF_DIR) {
                    sh 'terraform init -reconfigure -input=false'
                }
            }
        }

        stage('Plan') {
            steps {
                dir(env.TF_DIR) {
                    withCredentials([string(credentialsId: 'db-password', variable: 'TF_VAR_db_password')]) {
                        script {
                            def mode = params.DESTROY ? '-destroy' : ''
                            sh "terraform plan -input=false ${mode} -var-file=dev.tfvars -out=tfplan"
                        }
                    }
                    // Readable plan as the artifact (the binary plan file is kept out of the archive on purpose).
                    sh 'terraform show -no-color tfplan > tfplan.txt'
                    archiveArtifacts artifacts: 'tfplan.txt'
                }
            }
        }

        stage('Approval') {
            steps {
                script {
                    def msg = params.DESTROY ? 'DESTROY the DEV environment?' : 'Apply this plan to DEV?'
                    input message: msg, ok: 'Yes, go ahead'
                }
            }
        }

        stage('Apply or destroy') {
            steps {
                dir(env.TF_DIR) {
                    sh 'terraform apply -input=false tfplan'
                }
            }
        }

        stage('Publish outputs') {
            when { expression { return !params.DESTROY } }
            steps {
                dir(env.TF_DIR) {
                    sh 'terraform output | tee outputs.txt'
                    archiveArtifacts artifacts: 'outputs.txt'
                }
            }
        }
    }

    post {
        success { echo params.DESTROY ? 'DEV environment destroyed.' : 'DEV environment applied.' }
        failure { echo 'Terraform pipeline FAILED - check the stage logs above.' }
    }
}
