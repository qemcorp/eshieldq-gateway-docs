Welcome to eShield-Q Gateway's documentation!
==============================================

**eShield-Q Gateway** is an IPsec VPN and Firewall built for cloud-native
network security. It connects sites and remote users over encryption seeded by
quantum entropy, protects every connection with post-quantum cryptography, keeps
keys safe at runtime with the patent-pending `SecureKey Cryptographic Library
<https://www.quantumemotion.com/>`_, and runs on Confidential Computing in
Azure, AWS and Google Cloud.

* :ref:`Quantum entropy <quantum_entropy>` continuously reseeds the system's random pool
  once the entropy service is configured.
* :ref:`Post-quantum cryptography <pqc_stack>` on the VPN, the Web UI, the REST
  API and SSH.
* :ref:`SecureKey <securekey_library>` keeps keys secure in memory and
  protected from attackers while they are in use.
* :ref:`Confidential Computing <confidential_computing>` keeps the running
  appliance out of the cloud host's reach.

This guide is published at
https://eshieldq-gateway-docs.readthedocs.io/en/latest/ and is also served by
every gateway at ``https://<management_ip_address>/docs/``.

The client SDK and API schema are published on PyPI (`eshieldq-gateway-client <https://pypi.org/project/eshieldq-gateway-client/>`__, `eshieldq-gateway-schemas <https://pypi.org/project/eshieldq-gateway-schemas/>`__)
and on GitHub (`qemcorp/eshieldq-gateway-client <https://github.com/qemcorp/eshieldq-gateway-client>`__, `qemcorp/eshieldq-gateway-schemas <https://github.com/qemcorp/eshieldq-gateway-schemas>`__).
The client SDK is installed by running:

.. code-block:: bash

   pip install eshieldq-gateway-client

eShield-Q Gateway is available for the following cloud providers:

* :ref:`Azure Cloud <azure_overview>`
* :ref:`Google Cloud <google_overview>`
* :ref:`AWS Cloud <aws_overview>`


Contents
--------

.. toctree::
   :caption: Get Started

   overview
   security_architecture
   quick_start
   getting_started

.. toctree::
   :caption: Deploy

   azure
   google
   aws

.. toctree::
   :caption: Administration

   user_management
   security_config
   updates
   device_license
   common_operations

.. toctree::
   :caption: Network & Firewall

   network
   access_control_lists

.. toctree::
   :caption: IPsec VPN

   ipsec
   site_to_site
   remote_access
   remote_access_clients
   authentication_profiles
   directory_auth
   certificates

.. toctree::
   :caption: Monitor & Troubleshoot

   system_monitor
   statistics
   troubleshooting
   faq

.. toctree::
   :caption: Reference

   api
   release_notes
   eula
   license
