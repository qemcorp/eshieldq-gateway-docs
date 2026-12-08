.. _google_overview:

---------------------------------
eShield-Q Gateway in Google Cloud
---------------------------------

The eShield-Q Gateway is available for the `Google Cloud <https://console.cloud.google.com/marketplace>`_.

This section describes how the eShield-Q Gateway integrates into a Google Cloud network.
The eShield-Q Gateway can be used to protect a Virtual Private Cloud (VPC) hosted in Google Cloud.
Using Google VPC peering, the eShield-Q Gateway can aggregate multiple private networks in Google Cloud and 
connect to remote cloud or on-premises network(s).

eShield-Q Gateway requires three network interfaces: a Management, a Private Network (LAN), and a Public-Network (WAN). 
The LAN and WAN interfaces must be configured using the GVNIC network interface and support high speed traffic.
The MGMT and WAN interfaces require Public IP addresses as they are accessible on the internet. 
The MGMT interface is further protected using Firewall rules that allow only SSH and HTTPS traffic to the MGMT Interface. 
The LAN interface use Network Routes to direct traffic destined for remote private networks through the eShield-Q Gateway.

The minimum virtual machine requirements for the eShield-Q Gateway is an X86-64 based platform with at least 8 vCPUs (e.g., c2-standard-8).
To achieve best performance a compute optimized instance type should be used. 

.. image:: images/Google_Cloud_Network.png
    :align: center


.. _google_confidential:

Confidential Computing in Google Cloud
--------------------------------------

Deploy the gateway as a Google Cloud **Confidential VM** so its memory is
encrypted with a key held in the processor and attested by the platform (what
this protects: :ref:`confidential_computing`).

* Choose an **n2d** or **c3d** machine type (for example ``n2d-standard-8``)
  in a zone that offers Confidential VMs.
* Enable the **Confidential VM service** and select **AMD SEV-SNP** as the
  Confidential Computing type. In the CLI or Terraform, pass
  ``--confidential-compute-type=SEV_SNP`` and
  ``--maintenance-policy=TERMINATE``.
* Keep the **Shielded VM** Secure Boot, vTPM and integrity monitoring enabled
  (see :ref:`google_platform_security`); the gateway seals its encrypted volume to
  the vTPM.
* Confirm after creation: ``gcloud compute instances describe`` shows
  ``confidentialInstanceType: SEV_SNP``, and the gateway's **System -> License**
  page shows the enrollment succeeded.

.. _google_platform_security:

Google Cloud Platform Security Settings
---------------------------------------

* **vTPM: always on.** Keep the Shielded VM **vTPM** and **integrity monitoring**
  enabled (``--shielded-vtpm --shielded-integrity-monitoring``).
* **Secure Boot: on.** The image carries its own UEFI keys, so Shielded VM Secure
  Boot verifies its boot chain (``--shielded-secure-boot``).
* **Restrict who can reach the VM's disks and console.** Any identity that can
  write the boot disk, create it from a snapshot or image, or connect to the serial
  port shares responsibility for the gateway: see :ref:`cloud_platform_security`.

.. _install_google:

Google Cloud Installation
-------------------------
The `gcloud <https://cloud.google.com/sdk/docs/install>`_ utility can be used to setup the necessary resources for the eShield-Q Gateway. 

Terraform can be used with the eShield-Q Gateway Terraform Module (`qemcorp/eshieldq-gateway-terraform <https://github.com/qemcorp/eshieldq-gateway-terraform>`__ on GitHub).

Below is an example script to create the eShield-Q Gateway in Google Cloud - update the variables to match your account and network.

Create the Networks and Subnets for the eShield-Q Gateway:

.. code-block:: bash
    
    # update these to match your account
    PROJECT="my-project"
    REGION="us-west2"
    STORAGE_BUCKET="bucket-1"

    # Name the resources required by the eShield-Q Gateway
    WAN_NET_NAME="wan-vpc"
    WAN_PUBLIC_IP_NAME="wan-ip"
    WAN_SUBNET_NAME="wan-subnet"
    WAN_SUBNET="10.0.0.0/24"

    LAN_NET_NAME="lan-vpc"
    LAN_SUBNET_NAME="lan-subnet"
    LAN_SUBNET="10.0.1.0/24"

    MGMT_NET_NAME="mgmt-vpc"
    MGMT_PUBLIC_IP_NAME="mgmt-ip"
    MGMT_SUBNET_NAME="lan-subnet"
    MGMT_SUBNET="10.0.2.0/24"    

    # create Network and Subnets for WAN
    echo "Creating subnet $WAN_NET_NAME and $WAN_SUBNET_NAME"
    gcloud compute networks create ${WAN_NET_NAME} --subnet-mode custom
    gcloud compute networks subnets create ${WAN_SUBNET_NAME} \
    --network ${WAN_NET_NAME} --range ${WAN_SUBNET} --region ${REGION}

    # create Network and Subnets for LAN
    echo "Creating subnet $LAN_NET_NAME and $LAN_SUBNET_NAME"
    gcloud compute networks create ${LAN_NET_NAME} --subnet-mode custom
    gcloud compute networks subnets create ${LAN_SUBNET_NAME} \
    --network ${LAN_NET_NAME} --range ${LAN_SUBNET} --region ${REGION}

    # create Network and Subnets for MGMT
    echo "Creating subnet $MGMT_NET_NAME and $MGMT_SUBNET_NAME"
    gcloud compute networks create ${MGMT_NET_NAME} --subnet-mode custom
    gcloud compute networks subnets create ${MGMT_SUBNET_NAME} \
    --network ${MGMT_NET_NAME} --range ${MGMT_SUBNET} --region ${REGION}

Allocate public IPs for WAN and MGMT

.. code-block:: bash    

    # create new public IPs for WAN and MGMT (or use existing available public IPs)
    gcloud compute addresses create ${WAN_PUBLIC_IP_NAME} --region ${REGION}
    gcloud compute addresses create ${MGMT_PUBLIC_IP_NAME} --region ${REGION}

Create Firewall rules for the MGMT Network:

.. code-block:: bash

    # the public address range(s) your administrators connect from;
    # never 0.0.0.0/0, which opens management to the whole internet
    ADMIN_CIDR="203.0.113.4/32"

    # allow SSH and HTTPS on the MGMT network from ADMIN_CIDR only
    gcloud compute firewall-rules create allow-https-ssh \
    --network ${MGMT_NET_NAME} \
    --allow tcp:443,tcp:22 \
    --source-ranges "${ADMIN_CIDR}"

Setup the SSH key pair:

.. code-block:: bash

    # save the private key in a secure location
    # used for SSH access to the eShield-Q Gateway
    PRIV_KEY_FILE="ssh_key"
    PUB_KEY_FILE="${PRIV_KEY_FILE}.pub"
    ssh-keygen -t rsa -b 4096 -N '' -f ${PRIV_KEY_FILE} -C ""
    
    # pre-pend 'ssh_admin:' to the public key (required)
    SSH_ADMIN_KEY_FILE="${PRIV_KEY_FILE}.pub.ssh_admin"
    echo "ssh_admin:$(cat ${PUB_KEY_FILE})" > ${SSH_ADMIN_KEY_FILE}
    echo "Using SSH Key ${SSH_ADMIN_KEY_FILE} for $vm_name"


Create the eShield-Q Gateway Virtual Machine:

.. code-block:: bash

    # the image family always resolves to the latest eShield-Q Gateway version
    IMAGE_PROJECT="qema-public"
    IMAGE_FAMILY="eshieldq-gateway"

    ZONE="${REGION}-a"

    # chose a VM size that supports GVNIC, and has at least 8 vCPUs
    INSTANCE_NAME="eshieldq-gateway-vm1"
    MACHINE_TYPE="c2-standard-8"
    # GVNIC_QUEUES can grow depending on the number of vCPUs in the VM
    GVNIC_QUEUES="2"

    # a dedicated service account that holds no roles; the appliance needs no Google API access
    SERVICE_ACCOUNT_NAME="eshieldq-gateway-vm"
    SERVICE_ACCOUNT="${SERVICE_ACCOUNT_NAME}@${PROJECT}.iam.gserviceaccount.com"
    gcloud iam service-accounts create ${SERVICE_ACCOUNT_NAME} --project ${PROJECT}

    # create the eShield-Q Gateway VM
    gcloud compute instances create ${INSTANCE_NAME} \
    --image-project ${IMAGE_PROJECT} \
    --image-family ${IMAGE_FAMILY} \
    --machine-type ${MACHINE_TYPE} \
    --zone ${ZONE} \
    --metadata-from-file ssh-keys=${SSH_ADMIN_KEY_FILE} \
    --metadata=block-project-ssh-keys=TRUE \
    --service-account=${SERVICE_ACCOUNT} --no-scopes \
    --network-interface network=${MGMT_NET_NAME},subnet=${MGMT_SUBNET_NAME},address=${MGMT_PUBLIC_IP_NAME},stack-type=IPV4_ONLY,nic-type=VIRTIO_NET \
    --network-interface network=${WAN_NET_NAME},subnet=${WAN_SUBNET_NAME},address=${WAN_PUBLIC_IP_NAME},stack-type=IPV4_ONLY,nic-type=GVNIC,queue-count=${GVNIC_QUEUES} \
    --network-interface network=${LAN_NET_NAME},subnet=${LAN_SUBNET_NAME},no-address,stack-type=IPV4_ONLY,nic-type=GVNIC,queue-count=${GVNIC_QUEUES} \
    --shielded-secure-boot --shielded-vtpm --shielded-integrity-monitoring \
    --can-ip-forward


.. note::
    ``block-project-ssh-keys=TRUE`` keeps every key set in the project's metadata off this VM, so
    only the administrator key you pass above can log in. ``--service-account`` with ``--no-scopes``
    gives the VM an identity that holds no Google API access, so a compromised appliance cannot use
    the VM's metadata credentials against your project.

.. note::
    The order of the Network Interfaces matters and must be: MGMT, WAN, LAN. At first boot the
    eShield-Q Gateway gives WAN to the second network interface and LAN to the third; their
    subnets and private IP addresses do not affect the roles, so any address ranges work.
    These roles can be re-assigned only before any interface address, route, ACL rule or IPsec
    connection is saved (reboot required).

    see :ref:`interface_role_assignment`



Initial Login 
------------------------------------------

Once the VM has been created, login using SSH to the VM:

.. code-block:: bash

    # The SSH Private Key file 
    PRIV_KEY_FILE="<path_to_SSH_private_key>"

    echo "MGMT Public IP:"
    MGMT_PUB_IP=$(gcloud compute instances describe ${INSTANCE_NAME} --zone $ZONE --format='get(networkInterfaces[0].accessConfigs[0].natIP)')

    ssh -i ${PRIV_KEY_FILE} ssh_admin@${MGMT_PUB_IP}


.. note::
    SSH and HTTPS are enabled by default for the VM.
    See :ref:`initial_user` for details on how to add an initial user.

.. _google_traffic_setup:

Traffic setup
-------------
To allow traffic in a private network (LAN) to be sent through the eShield-Q Gateway the following must be done:

1. Setup a Firewall rule to allow ingress LAN traffic to the eShield-Q Gateway:

.. code-block:: bash

    # only the private networks whose traffic the gateway carries: the LAN
    # subnet and any peered VPC ranges, plus the remote sites' private ranges
    # reached over the VPN (connections they start arrive with their own
    # source addresses); comma-separated, never 0.0.0.0/0
    REMOTE_LANS="192.0.2.0/24"
    fw_name="lan-allow-ingress"
    gcloud compute firewall-rules create $fw_name \
    --network ${LAN_NET_NAME} \
    --allow all \
    --priority 1000 \
    --source-ranges "${LAN_SUBNET},${REMOTE_LANS}"

2. Setup a static route to send traffic through the eShield-Q Gateway:

.. code-block:: bash

    # get the Private IP address for the gateway's LAN subnet
    gw_ip=$(gcloud compute instances describe ${INSTANCE_NAME} --zone ${ZONE} --format='get(networkInterfaces[2].networkIP)')
    
    route_name="remote-lan-to-eshieldq-gateway"
    # Route traffic in 10.0.1.0/24 through the eShield-Q Gateway
    gcloud compute routes create $route_name \
    --network ${LAN_NET_NAME} \
    --next-hop-address ${gw_ip} \
    --destination-range 10.0.1.0/24    