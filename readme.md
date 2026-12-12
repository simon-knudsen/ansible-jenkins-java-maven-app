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
- **Secure credential handling:** SSH keys and AWS credentials are stored in Jenkins and copied to the Control Node at runtime; nothing secret is committed to Git.

<br>

## 🏗️ Architecture

The project uses three types of servers:

| Server | Hosted on | Role |
|---|---|---|
| Jenkins Server | DigitalOcean (Jenkins in Docker) | Runs the CI/CD pipeline |
| Ansible Control Node | DigitalOcean (Ubuntu 24.04) | Receives and executes the Ansible playbook |
| 2 × Managed Nodes | AWS EC2 (Amazon Linux 2023) | Servers configured by Ansible |

**Important:** Jenkins does not connect directly to the EC2 instances. It transfers the required files and credentials to the Ansible Control Node. Ansible then connects to the managed EC2 instances over SSH.

![Jenkins and Ansible architecture](images/ansible-jenkins-architecture.png)

*Complete architecture showing Jenkins delegating server configuration to the Ansible Control Node, which manages the two AWS EC2 instances.*

<br>

## 📁 Project Files

| File | Purpose |
|---|---|
| [`Jenkinsfile`](Jenkinsfile) | Pipeline: copies files and credentials to the Control Node, then runs Ansible there |
| [`prepare-ansible-server.sh`](prepare-ansible-server.sh) | Installs Ansible and Boto3 on the Control Node |
| [`ansible/ansible.cfg`](ansible/ansible.cfg) | Ansible settings: inventory, remote user `ec2-user`, SSH key |
| [`ansible/inventory_aws_ec2.yaml`](ansible/inventory_aws_ec2.yaml) | `aws_ec2` dynamic inventory: running instances in `eu-central-1` |
| [`ansible/my-playbook.yaml`](ansible/my-playbook.yaml) | Installs Docker + Docker Compose, then verifies the installed versions |

### Jenkins credentials

| ID | Type | Used for |
|---|---|---|
| `ansible-server-key` | SSH username with private key (`root`) | Jenkins → Ansible Control Node |
| `ec2-server-key` | SSH username with private key (`ec2-user`) | Ansible Control Node → EC2 instances |
| `aws-credentials` | Secret file (AWS credentials file) | Boto3 / `aws_ec2` dynamic inventory on the Control Node |

<br>

## ⚙️ How the Pipeline Works

The pipeline consists of three stages:

1. **Declarative: Checkout SCM**: Jenkins clones this repository.
2. **Copy files to ansible server**: files and credentials are transferred to the Control Node.
3. **Execute ansible playbook**: the Control Node is prepared and the playbook is run against the EC2 instances.

![Jenkins Stage View with all three stages green](images/pipeline-overview-green.png)

*Jenkins Stage View of the successful run (build #1): all three stages completed, total run time about 2 min 35 s. The full console output of this build is shown in [Full Pipeline Run](#5-full-pipeline-run) below.*

<br>

### 1. Copy Files to the Ansible Control Node

Jenkins connects to the Control Node over SSH (`ansible-server-key`) and transfers:

- Ansible playbook, configuration file and dynamic inventory configuration → `/root/`
- SSH private key for the EC2 instances (`ec2-server-key`) → `/root/ssh-key.pem`
- AWS credentials (`aws-credentials`) → `/root/.aws/credentials`

```text
+ scp -o StrictHostKeyChecking=no ansible/ansible.cfg ansible/inventory_aws_ec2.yaml ansible/my-playbook.yaml root@68.183.43.64:/root
+ scp **** root@68.183.43.64:/root/ssh-key.pem
+ ssh -o StrictHostKeyChecking=no root@68.183.43.64 mkdir -p /root/.aws && chmod 700 /root/.aws
+ scp **** root@68.183.43.64:/root/.aws/credentials
```

*Jenkins masks the credential file paths as `****` in the log.*

<br>

### 2. Prepare the Control Node

Jenkins runs [`prepare-ansible-server.sh`](prepare-ansible-server.sh) on the Control Node. It installs **Ansible** and **Boto3** non-interactively and restricts the permissions of the SSH key and the AWS credentials file.

The `aws_ec2` inventory plugin uses Boto3 to ask the AWS API which EC2 instances are running. **Boto3 needs AWS credentials to do this.** The pipeline provides them from the Jenkins `aws-credentials` secret file, for an IAM identity that can list EC2 instances.

<br>

### 3. Discover the EC2 Instances

Before running the playbook, the pipeline prints the dynamic inventory. Both EC2 instances are discovered automatically, with no hardcoded IP addresses:

```text
Executing command on ansible-server[68.183.43.64]: ansible-inventory --graph sudo: false
@all:
  |--@ungrouped:
  |--@aws_ec2:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
  |--@tag_Name_managed_nodes:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
  |--@instance_type_t3_micro:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
```

<br>

### 4. Execute the Ansible Playbook

The playbook configures both EC2 instances:

1. Install Docker.
2. Start the Docker service.
3. Detect the machine architecture.
4. Install the matching Docker Compose CLI plugin.
5. Verify the installation by printing the Docker and Docker Compose versions.

Verification output from both hosts:

```text
TASK [Show installed versions] *************************************************
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com] => {
    "msg": [
        "Docker version 25.0.14, build 0bab007",
        "Docker Compose version v5.8.1"
    ]
}
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com] => {
    "msg": [
        "Docker version 25.0.14, build 0bab007",
        "Docker Compose version v5.8.1"
    ]
}
```

**PLAY RECAP:** both EC2 hosts were changed, with no failures or unreachable hosts:

```text
PLAY RECAP *********************************************************************
ec2-3-126-249-189.eu-central-1.compute.amazonaws.com : ok=11   changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
ec2-63-179-5-165.eu-central-1.compute.amazonaws.com : ok=11   changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0

Finished: SUCCESS
```

<br>

### 5. Full Pipeline Run

The complete, unedited Jenkins console output of the run is available below (click to expand), and as a file: [`docs/jenkins-console-output.txt`](docs/jenkins-console-output.txt).

<details>
<summary><b>📜 Full Jenkins console output (click to expand)</b></summary>

```text
Started by user simon
Obtained Jenkinsfile from git https://github.com/simon-knudsen/ansible-jenkins-java-maven-app.git
[Pipeline] Start of Pipeline
[Pipeline] node
Running on Jenkins in /var/jenkins_home/workspace/ansible-pipeline
[Pipeline] {
[Pipeline] stage
[Pipeline] { (Declarative: Checkout SCM)
[Pipeline] checkout
Selected Git installation does not exist. Using Default
The recommended git tool is: NONE
No credentials specified
Cloning the remote Git repository
Cloning repository https://github.com/simon-knudsen/ansible-jenkins-java-maven-app.git
 > git init /var/jenkins_home/workspace/ansible-pipeline # timeout=10
Fetching upstream changes from https://github.com/simon-knudsen/ansible-jenkins-java-maven-app.git
 > git --version # timeout=10
 > git --version # 'git version 2.47.3'
 > git fetch --tags --force --progress -- https://github.com/simon-knudsen/ansible-jenkins-java-maven-app.git +refs/heads/*:refs/remotes/origin/* # timeout=10
 > git config remote.origin.url https://github.com/simon-knudsen/ansible-jenkins-java-maven-app.git # timeout=10
 > git config --add remote.origin.fetch +refs/heads/*:refs/remotes/origin/* # timeout=10
Avoid second fetch
 > git rev-parse refs/remotes/origin/master^{commit} # timeout=10
Checking out Revision 1dc235ea8df3e37e7ba299581b85515bc21c4ce9 (refs/remotes/origin/master)
 > git config core.sparsecheckout # timeout=10
 > git checkout -f 1dc235ea8df3e37e7ba299581b85515bc21c4ce9 # timeout=10
Commit message: "Merge feature/ansible into master"
First time build. Skipping changelog.
[Pipeline] }
[Pipeline] // stage
[Pipeline] withEnv
[Pipeline] {
[Pipeline] withEnv
[Pipeline] {
[Pipeline] stage
[Pipeline] { (copy files to ansible server)
[Pipeline] script
[Pipeline] {
[Pipeline] echo
copying all neccessary files to ansible control node
[Pipeline] sshagent
[ssh-agent] Using credentials root
$ ssh-agent
SSH_AUTH_SOCK=/tmp/ssh-ACwEhn4r0cqN/agent.856
SSH_AGENT_PID=860
Running ssh-add (command line suppressed)
[ssh-agent] Started.
[Pipeline] {
[Pipeline] sh
+ scp -o StrictHostKeyChecking=no ansible/ansible.cfg ansible/inventory_aws_ec2.yaml ansible/my-playbook.yaml root@68.183.43.64:/root
Warning: Permanently added '68.183.43.64' (ED25519) to the list of known hosts.
[Pipeline] withCredentials
Masking supported pattern matches of $keyfile
[Pipeline] {
[Pipeline] sh
+ scp **** root@68.183.43.64:/root/ssh-key.pem
[Pipeline] }
[Pipeline] // withCredentials
[Pipeline] withCredentials
Masking supported pattern matches of $AWS_CREDS
[Pipeline] {
[Pipeline] sh
+ ssh -o StrictHostKeyChecking=no root@68.183.43.64 mkdir -p /root/.aws && chmod 700 /root/.aws
[Pipeline] sh
+ scp **** root@68.183.43.64:/root/.aws/credentials
[Pipeline] }
[Pipeline] // withCredentials
[Pipeline] }
$ ssh-agent -k
unset SSH_AUTH_SOCK;
unset SSH_AGENT_PID;
echo Agent pid 860 killed;
[ssh-agent] Stopped.
[Pipeline] // sshagent
[Pipeline] }
[Pipeline] // script
[Pipeline] }
[Pipeline] // stage
[Pipeline] stage
[Pipeline] { (execute ansible playbook)
[Pipeline] script
[Pipeline] {
[Pipeline] echo
calling ansible playbook to configure ec2 instances
[Pipeline] withCredentials
Masking supported pattern matches of $keyfile
[Pipeline] {
[Pipeline] sshScript
Executing script on ansible-server[68.183.43.64]: /var/jenkins_home/workspace/ansible-pipeline/prepare-ansible-server.sh
Hit:1 http://security.ubuntu.com/ubuntu noble-security InRelease
Hit:2 http://mirrors.digitalocean.com/ubuntu noble InRelease
Hit:3 http://mirrors.digitalocean.com/ubuntu noble-updates InRelease
Hit:4 http://mirrors.digitalocean.com/ubuntu noble-backports InRelease
Hit:5 https://repos-droplet.digitalocean.com/apt/droplet-agent main InRelease
Hit:6 https://repos.insights.digitalocean.com/apt/do-agent main InRelease
Reading package lists...

Reading package lists...

Building dependency tree...

Reading state information...
python3-boto3 is already the newest version (1.34.46+dfsg-1ubuntu1).
python3-boto3 set to manually installed.
The following additional packages will be installed:
  ansible-core python3-argcomplete python3-dnspython python3-kerberos
  python3-libcloud python3-lockfile python3-ntlm-auth python3-passlib
  python3-requests-ntlm python3-resolvelib python3-selinux python3-simplejson
  python3-winrm python3-xmltodict
Suggested packages:
  cowsay sshpass python3-trio python3-aioquic python3-h2 python3-httpx
  python3-httpcore python-lockfile-doc
The following NEW packages will be installed:
  ansible ansible-core python3-argcomplete python3-dnspython python3-kerberos
  python3-libcloud python3-lockfile python3-ntlm-auth python3-passlib
  python3-requests-ntlm python3-resolvelib python3-selinux python3-simplejson
  python3-winrm python3-xmltodict
0 upgraded, 15 newly installed, 0 to remove and 98 not upgraded.
Need to get 19.5 MB of archives.
After this operation, 315 MB of additional disk space will be used.
Get:1 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-resolvelib all 1.0.1-1 [25.7 kB]
Get:2 http://mirrors.digitalocean.com/ubuntu noble-updates/main amd64 python3-dnspython all 2.6.1-1ubuntu1.1 [164 kB]
Get:3 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 ansible-core all 2.16.3-0ubuntu2 [1280 kB]
Get:4 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 ansible all 9.2.0+dfsg-0ubuntu5 [16.4 MB]
Get:5 http://mirrors.digitalocean.com/ubuntu noble-updates/universe amd64 python3-argcomplete all 3.1.4-1ubuntu0.1 [33.8 kB]
Get:6 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-kerberos amd64 1.1.14-3.1build9 [21.2 kB]
Get:7 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-lockfile all 1:0.12.2-3 [13.7 kB]
Get:8 http://mirrors.digitalocean.com/ubuntu noble/main amd64 python3-simplejson amd64 3.19.2-1build2 [54.5 kB]
Get:9 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-libcloud all 3.4.1-5 [751 kB]
Get:10 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-ntlm-auth all 1.5.0-1 [21.3 kB]
Get:11 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-requests-ntlm all 1.1.0-3 [6308 B]
Get:12 http://mirrors.digitalocean.com/ubuntu noble-updates/universe amd64 python3-selinux amd64 3.5-2ubuntu2.1 [165 kB]
Get:13 http://mirrors.digitalocean.com/ubuntu noble-updates/main amd64 python3-xmltodict all 0.13.0-1ubuntu0.24.04.1 [14.3 kB]
Get:14 http://mirrors.digitalocean.com/ubuntu noble/universe amd64 python3-winrm all 0.4.3-2 [31.9 kB]
Get:15 http://mirrors.digitalocean.com/ubuntu noble/main amd64 python3-passlib all 1.7.4-4 [476 kB]
Fetched 19.5 MB in 2s (7872 kB/s)
Selecting previously unselected package python3-resolvelib.
(Reading database ... 
(Reading database ... 5%
(Reading database ... 10%
(Reading database ... 15%
(Reading database ... 20%
(Reading database ... 25%
(Reading database ... 30%
(Reading database ... 35%
(Reading database ... 40%
(Reading database ... 45%
(Reading database ... 50%
(Reading database ... 55%
(Reading database ... 60%

(Reading database ... 65%
(Reading database ... 70%
(Reading database ... 
75%
(Reading database ... 80%
(Reading database ... 
85%
(Reading database ... 90%
(Reading database ... 95%

(Reading database ... 100%

(Reading database ... 106768 files and directories currently installed.)
Preparing to unpack .../00-python3-resolvelib_1.0.1-1_all.deb ...
Unpacking python3-resolvelib (1.0.1-1) ...
Selecting previously unselected package python3-dnspython.
Preparing to unpack .../01-python3-dnspython_2.6.1-1ubuntu1.1_all.deb ...

Unpacking python3-dnspython (2.6.1-1ubuntu1.1) ...
Selecting previously unselected package ansible-core.

Preparing to unpack .../02-ansible-core_2.16.3-0ubuntu2_all.deb ...

Unpacking ansible-core (2.16.3-0ubuntu2) ...
Selecting previously unselected package ansible.
Preparing to unpack .../03-ansible_9.2.0+dfsg-0ubuntu5_all.deb ...

Unpacking ansible (9.2.0+dfsg-0ubuntu5) ...

Selecting previously unselected package python3-argcomplete.
Preparing to unpack .../04-python3-argcomplete_3.1.4-1ubuntu0.1_all.deb ...
Unpacking python3-argcomplete (3.1.4-1ubuntu0.1) ...
Selecting previously unselected package python3-kerberos.

Preparing to unpack .../05-python3-kerberos_1.1.14-3.1build9_amd64.deb ...

Unpacking python3-kerberos (1.1.14-3.1build9) ...
Selecting previously unselected package python3-lockfile.
Preparing to unpack .../06-python3-lockfile_1%3a0.12.2-3_all.deb ...
Unpacking python3-lockfile (1:0.12.2-3) ...
Selecting previously unselected package python3-simplejson.

Preparing to unpack .../07-python3-simplejson_3.19.2-1build2_amd64.deb ...
Unpacking python3-simplejson (3.19.2-1build2) ...
Selecting previously unselected package python3-libcloud.
Preparing to unpack .../08-python3-libcloud_3.4.1-5_all.deb ...
Unpacking python3-libcloud (3.4.1-5) ...
Selecting previously unselected package python3-ntlm-auth.
Preparing to unpack .../09-python3-ntlm-auth_1.5.0-1_all.deb ...
Unpacking python3-ntlm-auth (1.5.0-1) ...
Selecting previously unselected package python3-requests-ntlm.
Preparing to unpack .../10-python3-requests-ntlm_1.1.0-3_all.deb ...
Unpacking python3-requests-ntlm (1.1.0-3) ...

Selecting previously unselected package python3-selinux.
Preparing to unpack .../11-python3-selinux_3.5-2ubuntu2.1_amd64.deb ...
Unpacking python3-selinux (3.5-2ubuntu2.1) ...

Selecting previously unselected package python3-xmltodict.
Preparing to unpack .../12-python3-xmltodict_0.13.0-1ubuntu0.24.04.1_all.deb ...
Unpacking python3-xmltodict (0.13.0-1ubuntu0.24.04.1) ...
Selecting previously unselected package python3-winrm.
Preparing to unpack .../13-python3-winrm_0.4.3-2_all.deb ...

Unpacking python3-winrm (0.4.3-2) ...
Selecting previously unselected package python3-passlib.

Preparing to unpack .../14-python3-passlib_1.7.4-4_all.deb ...
Unpacking python3-passlib (1.7.4-4) ...
Setting up python3-lockfile (1:0.12.2-3) ...
Setting up python3-passlib (1.7.4-4) ...
Setting up python3-ntlm-auth (1.5.0-1) ...
Setting up python3-resolvelib (1.0.1-1) ...
Setting up python3-kerberos (1.1.14-3.1build9) ...
Setting up python3-simplejson (3.19.2-1build2) ...
Setting up python3-xmltodict (0.13.0-1ubuntu0.24.04.1) ...
Setting up python3-dnspython (2.6.1-1ubuntu1.1) ...
Setting up python3-selinux (3.5-2ubuntu2.1) ...
Setting up python3-argcomplete (3.1.4-1ubuntu0.1) ...
Setting up python3-requests-ntlm (1.1.0-3) ...
Setting up ansible-core (2.16.3-0ubuntu2) ...
Setting up python3-libcloud (3.4.1-5) ...

Setting up python3-winrm (0.4.3-2) ...

Setting up ansible (9.2.0+dfsg-0ubuntu5) ...
Processing triggers for man-db (2.12.0-4build2) ...

Running kernel seems to be up-to-date.

No services need to be restarted.

No containers need to be restarted.

No user sessions are running outdated binaries.

No VM guests are running outdated hypervisor (qemu) binaries on this host.
[Pipeline] sshCommand
Executing command on ansible-server[68.183.43.64]: ansible-inventory --graph sudo: false
@all:
  |--@ungrouped:
  |--@aws_ec2:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
  |--@tag_Name_managed_nodes:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
  |--@instance_type_t3_micro:
  |  |--ec2-3-126-249-189.eu-central-1.compute.amazonaws.com
  |  |--ec2-63-179-5-165.eu-central-1.compute.amazonaws.com
[Pipeline] sshCommand
Executing command on ansible-server[68.183.43.64]: ansible-playbook my-playbook.yaml sudo: false

PLAY [Install Docker] **********************************************************

TASK [Gathering Facts] *********************************************************
[WARNING]: Platform linux on host ec2-3-126-249-189.eu-
central-1.compute.amazonaws.com is using the discovered Python interpreter at
/usr/bin/python3.9, but future installation of another Python interpreter could
change the meaning of that path. See https://docs.ansible.com/ansible-
core/2.16/reference_appendices/interpreter_discovery.html for more information.
[WARNING]: Platform linux on host ec2-63-179-5-165.eu-
central-1.compute.amazonaws.com is using the discovered Python interpreter at
/usr/bin/python3.9, but future installation of another Python interpreter could
change the meaning of that path. See https://docs.ansible.com/ansible-
core/2.16/reference_appendices/interpreter_discovery.html for more information.
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]

TASK [Install Docker] **********************************************************
changed: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]
changed: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]

TASK [Start docker daemon] *****************************************************
changed: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]
changed: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]

PLAY [Install Docker-compose] **************************************************

TASK [Gathering Facts] *********************************************************
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]

TASK [Create docker-compose directory] *****************************************
changed: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]
changed: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]

TASK [Get architecture of remote machine] **************************************
changed: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]
changed: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]

TASK [Install docker-compose] **************************************************
changed: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]
changed: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]

PLAY [Verify installation] *****************************************************

TASK [Gathering Facts] *********************************************************
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]

TASK [Get Docker version] ******************************************************
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]

TASK [Get Docker Compose version] **********************************************
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com]
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com]

TASK [Show installed versions] *************************************************
ok: [ec2-3-126-249-189.eu-central-1.compute.amazonaws.com] => {
    "msg": [
        "Docker version 25.0.14, build 0bab007",
        "Docker Compose version v5.8.1"
    ]
}
ok: [ec2-63-179-5-165.eu-central-1.compute.amazonaws.com] => {
    "msg": [
        "Docker version 25.0.14, build 0bab007",
        "Docker Compose version v5.8.1"
    ]
}

PLAY RECAP *********************************************************************
ec2-3-126-249-189.eu-central-1.compute.amazonaws.com : ok=11   changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
ec2-63-179-5-165.eu-central-1.compute.amazonaws.com : ok=11   changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   

[Pipeline] }
[Pipeline] // withCredentials
[Pipeline] }
[Pipeline] // script
[Pipeline] }
[Pipeline] // stage
[Pipeline] }
[Pipeline] // withEnv
[Pipeline] }
[Pipeline] // withEnv
[Pipeline] }
[Pipeline] // node
[Pipeline] End of Pipeline
Finished: SUCCESS
```

</details>

<br>

## 🔧 Troubleshooting: "no hosts matched"

An earlier run completed in Jenkins but configured nothing:

![Failed playbook run: no hosts matched](images/playbook-executed.png)

- **Symptom:** `Failed to parse /root/inventory_aws_ec2.yaml`, `Unable to parse config file: /root/.aws/credentials`, followed by `skipping: no hosts matched` for every play and an empty PLAY RECAP.
- **Cause:** the Ansible Control Node had no valid AWS credentials. Without them, Boto3 cannot query the AWS API, so the `aws_ec2` dynamic inventory returned no hosts. Ansible did not treat this as an error, so the Jenkins build still looked successful.
- **Fix:**
  - The AWS credentials are now stored in Jenkins as a **secret file** (`aws-credentials`). The pipeline copies them to `/root/.aws/credentials` on the Control Node.
  - The pipeline now runs `ansible-inventory --graph` before the playbook, so the discovered hosts are visible in the log.
  - The playbook ends with a verification play.
  - The preparation script runs non-interactively (`apt-get install -y`).

<br>

## 📚 What I Learned

- **Ansible:** Writing playbooks, configuring inventory, and automating server setup.
- **Dynamic Inventory:** Discovering AWS EC2 instances automatically using the Ansible `aws_ec2` plugin and Boto3, and that the Control Node needs AWS credentials for it to work.
- **Verifying automation:** A green pipeline is not proof that anything happened. Check the discovered inventory and the PLAY RECAP.
- **Jenkins:** Integrating Ansible into a CI/CD pipeline and orchestrating remote execution.
- **SSH & Credentials:** Managing SSH keys and secret files in Jenkins and transferring them securely between servers.
- **Linux Administration:** Preparing Ubuntu and Amazon Linux servers using Bash and package managers.
- **Automation:** Separating pipeline orchestration from configuration management using a dedicated Control Node.
