.. _updates:

Software Updates
================

.. _update_check:

Check for and Install Software Updates
--------------------------------------
Software updates are made available for the eShield-Q Gateway as features are added and bugs are fixed.

The eShield-Q Gateway can check for updates and download available software updates using the eShield-Q Gateway Management Interface.
The eShield-Q Gateway must be connected to the internet for software updates to be installed. 

The REST API or Web UI may be used to manage software updates.

**Before you begin.** Software updates are delivered only to enrolled, licensed
gateways. Check **System -> License** (or GET ``/api/identity/v1/status``): the
device must be **enrolled**, hold a **valid license** whose entitlements include
``swupdate``, and report **Update ready** (see :ref:`device_key_health`). A
gateway that is not enrolled, or whose license has expired or been revoked, is
refused by the update service and the check fails without downloading anything;
re-run enrollment first (see :ref:`device_enrollment`).

A reboot is required to complete all software updates.

The installed release is reported by ``GET /api/sys/v1/version``.

The Web UI System -> Maintenance page displays the current versions and allows the user to check for and install updates:

.. image:: images/UI/System_Admin_Update.png
    :align: center
    :scale: 50%

|


0. Backup the system configuration(s).
1. Check for updates: POST `/api/sys/v1/swupdate-check`
2. Get the status of the update check: GET  `/api/sys/v1/swupdate-check-status`
3. The Status will indicate that a new image has been downloaded (or that no update is available)
4. To install the new image: POST `/api/sys/v1/swupdate-install`
5. Poll the same status endpoint to track install progress: GET ``/api/sys/v1/swupdate-check-status`` (it reports the current update state, including install progress)
6. Once installation is successful the system must be rebooted
7. Reboot the system: POST `/api/sys/v1/reboot`
8. After reboot check the version: GET `/api/sys/v1/version`
9. If any failures occur check the software update log: GET `/api/sys/v1/logs/swupdate`

Software Update Security
------------------------
Software updates are signed and encrypted by Quantum eMotion, and only an
enrolled, licensed gateway can obtain one. On each check the gateway proves it
holds its device key by signing a one-time challenge from the licensing service,
presents its birth certificate and its license, and is granted a short-lived,
single-purpose download link only if the license is valid, unrevoked and carries
the ``swupdate`` entitlement for the gateway's update channel. It then downloads
the bundle over HTTPS from Quantum eMotion's content delivery network, verifies
the signature against the trust anchors built into the appliance, and only then
decrypts and installs it. An update that fails verification is never installed,
and there is no shared download credential that could be extracted from one
device and used by another.

Because the per-update decryption key is delivered through that licensed
exchange, uploading a ``.swu`` file by hand is not available on a licensed
gateway; updates arrive only through the check-and-install flow above.

The update installs to a standby image while the running image is untouched, so
an update can never strand the gateway. If the install does not complete (a
power failure or an unexpected reboot, for example), the gateway boots the
previous version and the update can be retried.

It is recommended to backup the configuration of the system prior to installing updates.








