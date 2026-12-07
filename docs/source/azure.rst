

.. _azure_overview:

--------------------------
eShield-Q Gateway in Azure
--------------------------
The eShield-Q Gateway is available for the `Microsoft Azure Cloud <https://azuremarketplace.microsoft.com/>`_.


The eShield-Q Gateway integrates into a Microsoft Azure network as shown below. 
In this example, the eShield-Q Gateway is used to protect Virtual Networks (VNETs) in different geographic regions
and to connect resources hosted in a different Cloud Service Provider (CSP). 
Further, the eShield-Q Gateway connects networks that are protected using an On-Premises Firewalls. 
The eShield-Q Gateway(s) are managed over the internet from the administrator source ranges you allow on the management interface; below shows management using On-Premises resources.

.. image:: images/azure-vnet.png
    :align: center


.. _azure_vm_overview:


Azure Virtual Machine Overview
------------------------------

The eShield-Q Gateway uses Microsoft Azure secure provisioning and Azure network resources allowing for fast and secure deployment. 
The eShield-Q Gateway requires three Network Interfaces:

* Local Area Network (LAN) used to connect to the private Virtual Network Subnet(s),
* Wide Area Network (WAN) used to connect to remote peer networks (internet connection), 
* Management (MGMT) interface used to manage the eShield-Q Gateway over SSH and HTTPS

The LAN and WAN interfaces require Accelerated Networking for high-bandwidth applications. 
The MGMT and WAN interfaces are allocated a Public IP address as they are accessible on the internet. 
The MGMT interface is further protected using a Network Security Group (NSG) that allows only SSH and HTTPS traffic to the MGMT Interface. 
The LAN interface use Azure Network Route Table to direct traffic destined for remote private networks through the eShield-Q Gateway

.. image:: images/azure-vm-setup.png
    :align: center


.. _azure_confidential:

Confidential Computing in Azure
-------------------------------

Deploy the gateway as an Azure **Confidential VM** so its memory is encrypted
with a key held in the processor and attested by the platform (what this
protects: :ref:`confidential_computing`).

* Choose a size from the **DCasv5 / DCadsv5** or **ECasv5 / ECadsv5** families
  (for example ``Standard_EC8ads_v5``) in a region that offers them.
* Set **Security type** to *Confidential virtual machines*; keep **vTPM** enabled
  and **Secure Boot** enabled (see :ref:`azure_platform_security`).
* In the CLI, set ``--security-type ConfidentialVM`` with
  ``--enable-secure-boot true --enable-vtpm true``. The Terraform module does this
  by default.
* Confirm after deployment: the VM's **Overview** shows *Security type:
  Confidential virtual machine*, and the gateway's **System -> License** page
  shows the enrollment succeeded (enrollment uses the platform attestation).

A standard size with **Trusted launch** still provides the vTPM, but memory is
not encrypted; use it only where no confidential size is available.

.. _azure_platform_security:

Azure Platform Security Settings
--------------------------------

* **vTPM: always on.** Deploy as *Trusted launch* or *Confidential virtual
  machines* with vTPM enabled; never as *Standard*, which has no vTPM.
* **Secure Boot: on.** The image carries its own UEFI keys, so Secure Boot
  verifies its boot chain under both security types.
* **Restrict who can reach the VM's disks and console.** Any identity that can
  write the OS disk, swap it from a snapshot, export it or use the serial console
  shares responsibility for the gateway: see :ref:`cloud_platform_security`.

.. _install_azure:

Microsoft Azure Cloud Installation
----------------------------------
The Azure Command Line utility 'az' can be used to setup the necessary resources for the eShield-Q Gateway. 

Create the Resource Group and Subnets for the eShield-Q Gateway:

.. code-block:: bash
    
    # update these to match your Azure Account settings
    REGION="westus2"
    RESOURCE_GROUP="my-resources"
    # Storage account for the serial console log (boot diagnostics): 3-24
    # lowercase letters and digits, unique across all of Azure
    STORAGE_ACCOUNT="eshieldqlogs$RANDOM"

    VNET_NAME="vnet-1"
    VNET_ADDR_PREFIX="10.0.0.0/16"
    
    WAN_SUBNET_NAME="wan-subnet"
    WAN_SUBNET="10.0.0.0/24"

    LAN_SUBNET_NAME="lan-subnet"
    LAN_SUBNET="10.0.1.0/24"

    MGMT_SUBNET_NAME="mgmt-subnet"
    MGMT_SUBNET="10.0.2.0/24"    

    # Create a new Resource Group
    az group create -n ${RESOURCE_GROUP} -l ${REGION}

    # Create the storage account that keeps the serial console log
    az storage account create -n ${STORAGE_ACCOUNT} -g ${RESOURCE_GROUP} -l ${REGION} \
        --sku Standard_LRS --allow-blob-public-access false --min-tls-version TLS1_2

    # Create a new VNET 
    az network vnet create \
            -n ${VNET_NAME} \
            -g ${RESOURCE_GROUP} \
            --address-prefixes ${VNET_ADDR_PREFIX}
    
    # Create the WAN Subnet
    az network vnet subnet create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        -n ${WAN_SUBNET_NAME} \
        --address-prefixes ${WAN_SUBNET}
    
    # Create the LAN Subnet
    az network vnet subnet create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        -n ${LAN_SUBNET_NAME} \
        --address-prefixes ${LAN_SUBNET}

    # Create the MGMT Subnet
    az network vnet subnet create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        -n ${MGMT_SUBNET_NAME} \
        --address-prefixes ${MGMT_SUBNET}

    # Create Public IP addresses for the WAN and MGMT subnets
    PUBLIC_WAN_IP_NAME="WAN-PUB-IP-1"
    PUBLIC_MGMT_IP_NAME="MGMT-PUB-IP-1"
    az network public-ip create \
        -g ${RESOURCE_GROUP} \
        -n ${PUBLIC_WAN_IP_NAME} \
        --allocation-method Static

    az network public-ip create \
        -g ${RESOURCE_GROUP} \
        -n ${PUBLIC_MGMT_IP_NAME} \
        --allocation-method Static

Create the Network Security Group for the MGMT Network:

.. code-block:: bash

    # create the network Security Group for the MGMT subnet
    MGMT_NSG_NAME="MGMT-NSG-1"
    az network nsg create \
    -n ${MGMT_NSG_NAME} \
    -g ${RESOURCE_GROUP}

    # the public address range(s) your administrators connect from;
    # never 0.0.0.0/0 or "*", which opens management to the whole internet
    ADMIN_CIDR="203.0.113.4/32"

    # Open SSH (port 22) and HTTPS (port 443) to MGMT port, from ADMIN_CIDR only
    az network nsg rule create \
        --name MGMT_Allow_SSH_HTTPS \
        --nsg-name ${MGMT_NSG_NAME} \
        -g "${RESOURCE_GROUP}" \
        --priority 100 \
        --access Allow \
        --source-address-prefixes "${ADMIN_CIDR}" \
        --destination-port-ranges 22 443 \
        --direction Inbound \
        --protocol Tcp


Create the MGMT, WAN and LAN Network Interfaces:

.. code-block:: bash

    MGMT_NIC_N="MGMT-nic"
    WAN_NIC_N="WAN-nic"
    LAN_NIC_N="LAN-nic"
    # create MGMT Network Interface
    az network nic create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        --subnet ${MGMT_SUBNET_NAME} \
        -n ${MGMT_NIC_N} \
        --public-ip-address ${PUBLIC_MGMT_IP_NAME} \
        --network-security-group ${MGMT_NSG_NAME}

    # Create WAN Network Interface (note Accelerated Network is required)
    echo "Creating NIC $WAN_NIC_N"
    az network nic create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        --subnet ${WAN_SUBNET_NAME} \
        -n ${WAN_NIC_N} \
        --public-ip-address ${PUBLIC_WAN_IP_NAME} \
        --ip-forward \
        --accelerated-networking

    # create LAN Network Interface (note Accelerated Network is required)
    az network nic create \
        -g ${RESOURCE_GROUP} \
        --vnet-name ${VNET_NAME} \
        --subnet ${LAN_SUBNET_NAME} \
        -n ${LAN_NIC_N} \
        --ip-forward \
        --accelerated-networking


Create the eShield-Q Gateway Virtual Machine:

.. code-block:: bash

    # The URN is publisher:offer:plan:version; "latest" is the newest version.
    # view all available eShield-Q Gateway versions:
    # az vm image list --publisher quantumemotionamerica --offer eshieldq-gateway --all
    GW_URN="quantumemotionamerica:eshieldq-gateway:full-access:latest"

    # accept the Marketplace terms once per subscription
    az vm image terms accept --urn ${GW_URN}
    ADMIN_USER="ssh_admin"

    # Disk Size must be >= 4 GB (the image's own disk size)
    DISK_SIZE="4"

    # Size must support: 3 NICs, Accelerated Networking and 8GB of RAM.
    # If the region has no capacity for it, Standard_D8s_v3 also works.
    VM_SIZE="Standard_F8s_v2"

    # The gateway takes its WAN and LAN roles from two VM tags, each the
    # private IPv4 address of that NIC (see the WAN and LAN roles section below)
    WAN_IP=$(az network nic show -g ${RESOURCE_GROUP} -n ${WAN_NIC_N} \
        --query 'ipConfigurations[0].privateIPAddress' -o tsv)
    LAN_IP=$(az network nic show -g ${RESOURCE_GROUP} -n ${LAN_NIC_N} \
        --query 'ipConfigurations[0].privateIPAddress' -o tsv)

    # create the eShield-Q Gateway VM: Trusted launch with the vTPM and
    # Secure Boot on (see Azure Platform Security Settings)
    az vm create \
        --resource-group ${RESOURCE_GROUP} \
        --security-type TrustedLaunch \
        --enable-vtpm true \
        --enable-secure-boot true \
        --image ${GW_URN} \
        --name eshieldq-gateway-gw1 \
        --os-disk-size-gb ${DISK_SIZE} \
        --size ${VM_SIZE} \
        --nics ${MGMT_NIC_N} ${WAN_NIC_N} ${LAN_NIC_N} \
        --tags sk_wan_ip=${WAN_IP} sk_lan_ip=${LAN_IP} \
        --enable-agent true \
        --boot-diagnostics-storage ${STORAGE_ACCOUNT} \
        --admin-username ${ADMIN_USER} \
        --generate-ssh-keys 


.. note::
    MGMT must be the first Network Interface. The ``--tags`` line tells the eShield-Q Gateway
    its WAN from its LAN on Azure, so it needs nothing more at first boot; without it you assign
    them at the first sign-in. See :ref:`azure_role_tags`.


.. _azure_role_tags:

WAN and LAN Roles
-----------------

The first Network Interface (the VM's primary NIC) is always MGMT. Azure does not present a VM's
other NICs to the VM in the order they are attached, so the eShield-Q Gateway cannot take WAN and
LAN from their position. There are two ways to give them their roles:

* **Tag the VM** (no further step): the gateway reads two tags on the VM at first boot and takes
  WAN and LAN from them. The Terraform module and the ``az vm create`` example above set them.
* **Assign them at the first sign-in**: without usable tags the gateway assigns no WAN or LAN role,
  and the Web UI asks you to choose them, then reboot. See
  :ref:`assigning the roles at the first sign-in <azure_role_first_login>`.

The two tags are:

.. list-table::
   :header-rows: 1
   :widths: 20 80

   * - Tag
     - Value
   * - ``sk_wan_ip``
     - The private IPv4 address of the WAN Network Interface (``WAN_IP`` in the commands above)
   * - ``sk_lan_ip``
     - The private IPv4 address of the LAN Network Interface (``LAN_IP`` in the commands above)

The tags must meet all of the following:

* They are tags on the **virtual machine** resource. Tags on the Network Interfaces or on the
  Resource Group are not read.
* The names are exactly ``sk_wan_ip`` and ``sk_lan_ip``, in lower case, and each appears once.
* Each value is an IPv4 address that belongs to exactly one of the VM's Network Interfaces, as
  shown under the interface's **IP configurations** in the Azure portal. IPv6 addresses are not
  accepted.
* Neither value is an address of the MGMT interface, and the two values name two different
  Network Interfaces.

Any address ranges work; the addresses only identify the interfaces.

**When the tags are read.** The gateway reads the tags when it boots without saved roles. Once the
roles are chosen, from the tags or in the Web UI, it saves them and does not read the tags again,
so changing or removing the tags afterwards changes nothing. To change the roles later, see
:ref:`interface_role_assignment`.

**If the tags are missing or wrong**, the gateway does not guess: it assigns no WAN or LAN role, the
data plane does not start and VPN traffic is stopped. MGMT stays reachable, and the serial console
(see :ref:`cli_docs`, or :ref:`the serial log <azure_serial_log>`) shows why, for example::

    vpp: Azure gives no WAN/LAN order: the VM carries 0 sk_wan_ip and 0 sk_lan_ip tag(s), not one of each
    vpp: ERROR: the cloud gives no WAN/LAN order and 2 candidate NICs remain for 2 role(s) (eth1 eth2); not guessing. On Azure, tag the VM sk_wan_ip and sk_lan_ip with the WAN and LAN NICs' private IPv4 addresses, then reboot, or choose WAN and LAN in the Web UI (Network -> Interfaces) and reboot. Nothing moved, nothing saved.

.. _azure_serial_log:

**Reading the serial log.** Download it with the Azure CLI (``az vm boot-diagnostics get-boot-log``
fails on some Azure CLI versions; this form works on all of them):

.. code-block:: bash

    LOG_URI=$(az vm boot-diagnostics get-boot-log-uris -g ${RESOURCE_GROUP} \
        -n eshieldq-gateway-gw1 --query serialConsoleLogBlobUri -o tsv)
    curl -s "${LOG_URI}" | grep 'vpp\['

The log keeps every boot since the VM was created, so the last matching lines are the current
boot's. Each line starts ``vpp[<process id>]:`` rather than ``vpp:``, and some end with a
``(derived: …)`` detail.

The interface names in the message (``eth1``, ``eth2``) are the gateway's own and are not the
Azure Network Interface names. Either assign the roles in the Web UI (below), or add or correct the
tags and restart the VM; the gateway reads them again at that boot:

.. code-block:: bash

    WAN_IP=$(az network nic show -g ${RESOURCE_GROUP} -n ${WAN_NIC_N} \
        --query 'ipConfigurations[0].privateIPAddress' -o tsv)
    LAN_IP=$(az network nic show -g ${RESOURCE_GROUP} -n ${LAN_NIC_N} \
        --query 'ipConfigurations[0].privateIPAddress' -o tsv)
    VM_ID=$(az vm show -g ${RESOURCE_GROUP} -n eshieldq-gateway-gw1 --query id -o tsv)

    # merge keeps any other tags on the VM
    az tag update --resource-id ${VM_ID} --operation merge \
        --tags sk_wan_ip=${WAN_IP} sk_lan_ip=${LAN_IP}

    az vm restart -g ${RESOURCE_GROUP} -n eshieldq-gateway-gw1

.. _azure_role_first_login:

**Assigning the roles at the first sign-in.** Open the Web UI on the MGMT public IP address and
sign in as an administrator (the first sign-in creates one, see :ref:`initial_user`). A notice on
every page says *WAN and LAN interfaces are not assigned; VPN traffic is stopped.*

#. Click **Assign**. The dialog shows why the gateway could not choose, and lists each Network
   Interface besides MGMT by the gateway's name for it, its MAC address and its private IPv4
   addresses.
#. Find each interface by its private IPv4 address, as shown under the Network Interface's
   **IP configurations** in the Azure portal, and choose the **WAN Interface** and the **LAN
   Interface**.
#. Click **Save**. The notice changes to *Interface roles saved; reboot to apply.*
#. Click **Reboot** and confirm. The gateway applies the roles at that boot and keeps them.

The same is available through the REST API: ``GET /api/interfaces/v1/roles/choice`` returns the
interfaces to choose from, and ``POST /api/interfaces/v1/roles`` assigns them (see
:ref:`network_api`).

**Checking the result.** When the gateway chooses the roles from the tags, the serial console shows
a line ``vpp: Roles chosen: WAN eth2, LAN eth1``; roles assigned in the Web UI are
applied without that line. Either way, on **Network -> Interfaces**, compare the MAC address of the
WAN and LAN interfaces with the MAC address of each Network Interface in the Azure portal.



Initial Login 
------------------------------------------

Once the VM has been created, login using SSH to the VM:

.. code-block:: bash

    # export the SSH from Azure if the VM has been created with a key pair
    PRIV_KEY_FILE="<path_to_SSH_private_key>"

    echo "MGMT Public IP:"
    MGMT_PUB_IP=$(az network public-ip show \
        -n ${PUBLIC_MGMT_IP_NAME} \
        -g ${RESOURCE_GROUP} \
        --query "{ipAddress:ipAddress}" \
        --output tsv)

    ssh -i ${PRIV_KEY_FILE} ${ADMIN_USER}@${MGMT_PUB_IP}


.. note::
    SSH and HTTPS are enabled by default for the VM.
    See :ref:`initial_user` for details on how to add an initial user.