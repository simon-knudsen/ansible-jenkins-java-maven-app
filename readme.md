# Ansible Integration with Jenkins CI/CD

Automate AWS EC2 server configuration using Ansible as part of a Jenkins CI/CD pipeline.

This project demonstrates how Jenkins can delegate infrastructure configuration to a dedicated Ansible Control Node, which then connects to and configures multiple AWS EC2 instances.

Instead of managing each server manually, Ansible uses a playbook and dynamic AWS inventory to automate the installation of Docker and Docker Compose across the managed instances.

<br>

## 🛠️ Technologies Used

| Technology | Purpose |
|---|---|
| Jenkins | CI/CD pipeline orchestration |
| Ansible | Automated server configuration |
| AWS EC2 | Managed servers |
| DigitalOcean | Hosts Jenkins and the Ansible Control Node |
| Python & Boto3 | AWS dynamic inventory |
| Docker | Container runtime installed on EC2 |
| Java & Maven | Application and build tooling |
| Linux & Bash | Server administration and scripting |
| Git & GitHub | Source control |

<br>

## ✨ Key Features

- **Jenkins CI/CD integration:** Automates the execution of Ansible as part of a Jenkins pipeline.
- **Dedicated Ansible Control Node:** Separates configuration management from the Jenkins server.
- **Dynamic AWS inventory:** Discovers EC2 instances in AWS instead of relying on hardcoded IP addresses.
- **Automated server configuration:** Installs Docker and Docker Compose on managed EC2 instances.
- **SSH-based communication:** Uses SSH credentials to securely connect between servers.

<br>

## 🏗️ Architecture

The project uses three types of servers:

| Server | Hosted on | Role |
|---|---|---|
| Jenkins Server | DigitalOcean | Runs the CI/CD pipeline |
| Ansible Control Node | DigitalOcean (Ubuntu) | Receives and executes the Ansible playbook |
| 2 × Managed Nodes | AWS EC2 (Amazon Linux) | Servers configured by Ansible |

**Important:** Jenkins does not connect directly to the EC2 instances. It transfers the required files and credentials to the Ansible Control Node. Ansible then connects to the managed EC2 instances over SSH.

<!-- NEW DIAGRAM: Create and save as images/ansible-jenkins-architecture.png -->

![Jenkins and Ansible architecture](images/ansible-jenkins-architecture.png)

*Complete architecture showing Jenkins delegating server configuration to the Ansible Control Node, which manages the two AWS EC2 instances.*

<br>

## ⚙️ How the Pipeline Works

The Jenkins pipeline automates the preparation and execution of Ansible on the remote Control Node.

<br>

### 1. Copy Files to the Ansible Control Node

Jenkins connects to the Control Node using SSH credentials and transfers the required files:

- Ansible playbook
- Ansible configuration file
- Dynamic inventory configuration
- SSH private key for accessing the EC2 instances

<br>

![Jenkins stage view after the copy stage](images/copy_files_to_ansible_server.png)

*Jenkins pipeline stage responsible for transferring files to the Ansible Control Node.*

<br>

![Files present on the Ansible Control Node](images/files_copied.png)

*Files transferred to the Control Node.*

<br>

### 2. Prepare the Control Node

Jenkins executes a preparation script on the remote server to install the required dependencies:

- Ansible
- Python 3
- Boto3

Boto3 allows Ansible to query AWS and discover EC2 instances through its dynamic inventory plugin.

![Ansible Control Node preparation](images/shell%20script.png)

*Jenkins remotely executes the preparation script on the Ansible Control Node.*

<br>

### 3. Execute the Ansible Playbook

Once the Control Node is prepared, Jenkins executes the Ansible playbook remotely.

The playbook is designed to use AWS EC2 dynamic inventory to discover the managed instances and run the following tasks:

1. Install Docker.
2. Start the Docker service.
3. Detect the machine architecture.
4. Install the matching Docker Compose CLI plugin.

![Ansible playbook execution output](images/playbook-executed.png)

*The playbook execution output. In this run, the dynamic inventory failed to load, so no managed hosts matched the playbook.*

<br>

### 4. Pipeline Execution

The Jenkins pipeline consists of three stages:

1. Declarative: Checkout SCM
2. Copy files to Ansible server
3. Execute Ansible playbook

![Jenkins pipeline stage view](images/ansible-playbook-success.png)

*Jenkins pipeline showing all three stages completed.*

<br>

## 📚 What I Learned

- **Ansible:** Writing playbooks, configuring inventory, and automating server setup.
- **Dynamic Inventory:** Discovering AWS EC2 instances automatically using the Ansible AWS EC2 plugin and Boto3.
- **Jenkins:** Integrating Ansible into a CI/CD pipeline and orchestrating remote execution.
- **SSH & Credentials:** Managing SSH access and transferring private keys between servers.
- **Linux Administration:** Preparing Ubuntu and Amazon Linux servers using Bash and package managers.
- **Automation:** Separating pipeline orchestration from configuration management using a dedicated Control Node.
