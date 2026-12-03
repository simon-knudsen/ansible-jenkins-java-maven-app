# Ansible Integration in Jenkins

A demo project that integrates **Ansible** into a **Jenkins** CI/CD pipeline. Jenkins connects to a dedicated Ansible Control Node, copies the playbook, configuration files, and SSH keys to it, prepares the server, and then runs the playbook there to configure two AWS EC2 instances (the Managed Nodes).

## Technologies Used

Ansible · Jenkins · DigitalOcean · AWS · Boto3 · Docker · Java · Maven · Linux · Git

## Project Description

- Create and configure a dedicated server for Jenkins
- Create and configure a dedicated server for the Ansible Control Node
- Write an Ansible playbook that configures 2 EC2 instances
- Add SSH key file credentials in Jenkins for the Ansible Control Node server and the Ansible Managed Node servers
- Configure Jenkins to execute the Ansible playbook on the remote Ansible Control Node server as part of the CI/CD pipeline
- The Jenkinsfile does the following:
  1. Connects to the remote Ansible Control Node server
  2. Copies the Ansible playbook and configuration files to the remote Ansible Control Node server
  3. Copies the SSH keys for the Ansible Managed Node servers to the Ansible Control Node server
  4. Installs Ansible, Python 3 and Boto3 on the Ansible Control Node server
  5. With everything installed and copied, executes the playbook remotely on the Control Node, which configures the 2 EC2 Managed Nodes

## Architecture

The setup uses three kinds of servers:

| Server | Hosted on | Role |
|---|---|---|
| Jenkins server | DigitalOcean | Runs the CI/CD pipeline |
| Ansible Control Node | DigitalOcean (Ubuntu) | Holds the playbook and executes it |
| 2 × Managed Nodes | AWS EC2 (Amazon Linux, `eu-central-1`) | Configured by Ansible |

Jenkins never talks to the EC2 instances directly. It hands everything to the Control Node, and the Control Node connects to the Managed Nodes over SSH.

![Ansible Control Node managing two EC2 servers](images/nodes.png)
*The Ansible Server (Control Node) configures the two EC2 Managed Servers.*

## Project Structure

The pipeline and Ansible files are on the `feature/ansible` branch.

```
.
├── Jenkinsfile                    # Pipeline: copy files, then run the playbook remotely
├── prepare-ansible-server.sh      # Installs Ansible and Boto3 on the Control Node
└── ansible/
    ├── ansible.cfg                # Ansible defaults (inventory, remote user, key file)
    ├── inventory_aws_ec2.yaml     # Dynamic inventory using the aws_ec2 plugin
    └── my-playbook.yaml           # Installs Docker and Docker Compose on the EC2 nodes
```

### Ansible configuration

[`ansible/ansible.cfg`](ansible/ansible.cfg) disables host key checking, enables the `aws_ec2` inventory plugin, and connects as `ec2-user` using the SSH key that Jenkins copies to `~/ssh-key.pem`.

[`ansible/inventory_aws_ec2.yaml`](ansible/inventory_aws_ec2.yaml) uses a **dynamic inventory**. Instead of hard-coding IP addresses, Ansible queries AWS (through Boto3) for the EC2 instances in `eu-central-1` and groups them by tags and instance type.

### Playbook

[`ansible/my-playbook.yaml`](ansible/my-playbook.yaml) contains two plays that run against all discovered hosts:

1. **Install Docker**: installs Docker with `yum` and starts the Docker daemon.
2. **Install Docker Compose**: detects the machine architecture and downloads the matching Docker Compose CLI plugin into `~/.docker/cli-plugins`.

## Jenkins Setup

Two SSH credentials are stored in Jenkins:

| Credential ID | Used for |
|---|---|
| `ansible-server-key` | SSH access from Jenkins to the Ansible Control Node |
| `ec2-server-key` | SSH key the Control Node uses to reach the EC2 Managed Nodes |

The pipeline uses the **SSH Agent** and **SSH Pipeline Steps** plugins (`sshagent`, `sshScript`, `sshCommand`).

## Pipeline Stages

### Stage 1: Copy files to the Ansible server

Jenkins uses `scp` to copy everything in the `ansible/` folder to the Control Node's `/root` directory. It then copies the EC2 private key from the `ec2-server-key` credential to `/root/ssh-key.pem`, so Ansible can SSH into the Managed Nodes.

```groovy
sshagent(['ansible-server-key']) {
    sh "scp -o StrictHostKeyChecking=no ansible/* root@${ANSIBLE_SERVER}:/root"

    withCredentials([sshUserPrivateKey(credentialsId: 'ec2-server-key', keyFileVariable: 'keyfile', usernameVariable: 'user')]) {
        sh 'scp $keyfile root@$ANSIBLE_SERVER:/root/ssh-key.pem'
    }
}
```

![Jenkins stage view after the copy stage](images/copy_files_to_ansible_server.png)
*First pipeline run: the "copy files to ansible server" stage completes.*

After the stage runs, the playbook, configuration, inventory, and SSH key are all on the Control Node:

![Files present on the Ansible Control Node](images/files_copied.png)
*`ansible.cfg`, `inventory_aws_ec2.yaml`, `my-playbook.yaml` and `ssh-key.pem` copied to `/root` on the Control Node.*

### Stage 2: Prepare the server and execute the Ansible playbook

Jenkins opens an SSH session to the Control Node and first runs [`prepare-ansible-server.sh`](prepare-ansible-server.sh), which installs the tools the playbook needs:

```bash
#!/usr/bin/env bash

apt update
apt install ansible -y
apt install python3-boto3
```

![Jenkins running the prepare script on the Ansible server](images/shell%20script.png)
*Jenkins runs `prepare-ansible-server.sh` on the Ansible server through `sshScript`.*

With Ansible and Boto3 installed, Jenkins runs the playbook remotely:

```groovy
sshScript remote: remote, script: "prepare-ansible-server.sh"
sshCommand remote: remote, command: "ansible-playbook my-playbook.yaml"
```

![Ansible playbook output from the Jenkins console](images/playbook-executed.png)
*`ansible-playbook my-playbook.yaml` running on the Control Node. In this run the `aws_ec2` inventory could not be parsed because no AWS credentials were set up on the Control Node (`/root/.aws/credentials`), so no hosts were matched.*

Both stages complete successfully in the Jenkins stage view:

![Jenkins stage view with both stages successful](images/ansible-playbook-success.png)
*Run #2: "copy files to ansible server" and "execute ansible playbook" both pass.*

## Prerequisites

- A Jenkins server with the SSH Agent and SSH Pipeline Steps plugins installed
- An Ubuntu server for the Ansible Control Node, reachable from Jenkins as `root`
- 2 EC2 instances in `eu-central-1` running Amazon Linux, created with the key pair stored as `ec2-server-key`
- AWS credentials on the Control Node (for example `/root/.aws/credentials`) so the dynamic inventory can discover the EC2 instances
- `ANSIBLE_SERVER` in the Jenkinsfile set to the Control Node's IP address
