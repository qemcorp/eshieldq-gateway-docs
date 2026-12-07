.. _user_management:

User Management
===============

The eShield-Q Gateway supports user management via the REST API and CLI. The users created can login using a username + password
via the CLI or the REST API.

Each user has a **role** that determines what they are allowed to do. Passwords must be 14
characters or more and meet the minimum complexity requirements.

Multi-Factor Authentication can be enabled for any user account. The system security policy can be set to enforce MFA by all users.


.. _roles_and_permissions:

Roles and Permissions
---------------------

The eShield-Q Gateway provides two built-in roles:

* **Administrator** (``admin``) -- full read/write access to all device configuration, including
  user management and security settings. Administrators can add and remove users and perform all
  other tasks on the gateway.
* **Operator** (``operator``) -- a read-only role intended for monitoring. An operator can view
  device settings, configuration, and statistics through the same Web UI pages an administrator
  sees, but cannot make any changes. In the Web UI, configuration controls (create / edit / delete
  buttons and forms) are disabled for operators, and any attempt to modify configuration through
  the API is rejected with an HTTP ``403 Forbidden`` response.

Regardless of role, every user can manage their own account -- profile, password, and MFA settings.

What an operator can and cannot do:

.. list-table::
   :header-rows: 1
   :widths: 40 30 30

   * - Area
     - Administrator
     - Operator
   * - System, network, firewall (ACL), VPN, certificates, crypto -- *view* config and statistics
     - Yes
     - Yes (read-only)
   * - Changing any of the above configuration
     - Yes
     - No
   * - User management (add / remove users, SSH users)
     - Yes
     - No
   * - Security settings (MFA enforcement, token / password timeouts)
     - Yes
     - No
   * - Authentication, SSH, and audit logs
     - Yes
     - No

The role is selected when a user is created (see :ref:`adding_users`). The initial user is always
an administrator.

Permissions are organized as a matrix of **feature area** (system, network,
firewall, VPN, certificates, crypto, user/admin management, and monitoring) by
**access level** (none, read, or read-write). The built-in roles map to this
matrix as follows: an administrator has read-write access to every area; an
operator has read access to every area **except** user/admin management (which
includes user management, security settings, and authentication/audit logs),
where the operator has no access. The current role-to-area matrix is shown on
the Web UI **System -> Users & Access (Roles)** page and via the REST API ``GET /api/users/v1/roles``:

.. image:: images/UI/System_Roles.png
    :align: center
    :scale: 50%

|

.. _initial_user:

Adding an Initial User
----------------------

The eShield-Q Gateway requires an initial user to be setup before any other functionality can be enabled.
The initial user must be an administrator and should be set following the instructions below.
The REST API and CLI both support creation of the initial user.
Initial User Creation is a one time process and must be completed before any other functionality is enabled.

Initial user creation requires supplying the VM's cloud Instance ID, as shown in your cloud console.
The gateway accepts it only while no user exists.
Anyone who can read your cloud account or the VM's instance metadata can see the Instance ID, so create the initial administrator promptly after deploying.
If the gateway reports that it has no cloud instance ID, its cloud's metadata service did not answer when it started: restart the VM from your cloud console.

From the Web UI:

To create the initial user, enter at least one character in the username and password fields then select 'login' - the values used for this do not matter since there are no users yet.
Enter the details for the initial user as below:

.. image:: images/UI/Initial_User_Create_v2.png
    :align: center
    :scale: 50%


From the REST API:

* Use the ``/api/users/v2/initial`` endpoint to create an initial user
* This user is an administrator and these credentials should be used to add other users.
* Login with the username and password using the ``/api/auth/v2/token`` endpoint.

From the CLI:

* If an initial user does not exist the CLI will prompt for creation of an initial user.
* Provide the username and password for the initial administrator, and the VM's cloud Instance ID.
* Login with the username and password.


User Management
---------------

The Web UI allows administrators to manage users and user account settings.

Access User Management from the System -> Users & Access page:

.. image:: images/UI/System_Admin_Users.png
    :align: center
    :scale: 50%

|

User Settings including Profile, Password Changes, and OTP settings are available
from the **My Account** page, reached either from the user menu in the top bar or
from **System -> My Account** in the sidebar. In the Password section, **Change
Password** opens the form in a dialog; enter the current password, the new password
twice and, if OTP is enabled for your account, the current OTP code. A successful change
signs the session out.

.. image:: images/UI/User_Settings_Profile.png
    :align: center
    :scale: 50%

|

.. _adding_users:

------------
Adding Users
------------

From the REST API:

* Login with an administrator user.
* Use the ``/api/users/v1/register`` endpoint to create a new user.
* Provide the username and password and the desired role (``admin`` or ``operator``).

From the CLI:

* Login with an administrator user.
* Use the ``add_user`` command to create a new user.
* Provide the username and password and the desired role.

--------------------
Change User Password
--------------------

From the REST API:

* Login with as a user.
* Use the ``/api/auth/v1/change-password`` endpoint to change the password for the current user.
* Provide the current username and password and the new password.
* If OTP is enabled for the account, also provide the current OTP code in ``client_secret``.

From the CLI:

* Login as a user.
* Use the ``change_password`` command to change the password for the current user.
* Provide the current username and password and the new password.

A successful password change ends every session already open for that account,
including the one that made the request -- log in again with the new password.
This is what makes a password change an effective response to a session you
believe has been stolen.

--------------------------------
Reset Another User's Password
--------------------------------

An administrator can set a new password for another user, for example one who
has forgotten theirs. Resetting a password also signs that user out everywhere
and removes their OTP; they enroll a new authenticator from **My Account** (at
their next login, when OTP is enforced).

From the Web UI:

* Open **System -> Users & Access -> Users**.
* Choose **Actions -> Edit User** on the user's row.
* Enter the new password in **Reset Password (optional)** and again in **Confirm
  Password**, then save.

From the REST API:

* Login with an administrator user.
* ``PATCH /api/users/v1/<username>`` with ``{"password": "<new password>"}``.
  A field the endpoint does not define, such as ``new_password``, is refused
  with ``422``.

Your own password cannot be reset this way; change it from **My Account** (see
Change User Password above), which asks for your current password and OTP.

--------------
Removing Users
--------------

From the REST API:

* Login with an administrator user.
* ``DELETE /api/users/v1/<username>``

From the CLI:

* Login with an administrator user.
* Use the ``delete_user`` command to remove a user.
* Provide the username of the user to remove.

----------------------------------
Enable Multi-Factor Authentication
----------------------------------

eShield-Q Gateway supports Multi-Factor Authentication (MFA) for users via Timebased One-Time Password (TOTP).
The REST API and CLI can generate QRCodes which can be imported into Duo Security, Google Authenticator and other
MFA applications. Once enabled, users will be required to provide an OTP on login.

A refused login never says which of the username, password or OTP was wrong, and
a deactivated account cannot sign in: recheck all three. The CLI asks for the OTP
together with the password; press Enter if your account has none.

Web UI OTP settings are available on the **My Account** page (Multi-Factor Authentication section):

.. image:: images/UI/User_Settings_OTP.png
    :align: center
    :scale: 50%

|

.. important::

   The QR code is shown **once**, when you enroll. The appliance never returns
   the seed again. If you lose the authenticator, enroll again — that issues a
   new seed and retires the old one.

From the REST API:

* Sign in with your Username and Password.
* ``POST /api/auth/v1/otp/enroll`` with your current password. The response
  carries the ``otpauth://`` URI and a QR code, and an ``enrollment_id``.
* Use Duo Security or Google Authenticator to scan the QRCode.
* ``POST /api/auth/v1/otp/enable`` with the same password, the
  ``enrollment_id``, and a code from the authenticator. The factor is not
  active until this confirms it.
* Confirming ends every **other** session for the account and keeps the one
  that performed it. At your next login, provide the OTP in the
  ``/api/auth/v2/token`` ``client_secret`` field.

Replacing or removing the factor requires the current one-time password as
well as the password: ``POST /api/auth/v1/otp/disable`` with both.

.. important::

   **Every one-time password is single use** — The appliance records the code
   you present and refuses it if it is offered again, so a code that has
   already signed you in, confirmed an enrollment or removed a factor cannot be
   used a second time.

   Codes must also be presented in **strictly increasing** order. Once a code
   has been accepted, any code from the same 30-second window or an earlier one
   is refused, even if your authenticator is still showing it. If an operation
   is refused this way, wait for the authenticator to roll to the next code and
   try again.

   **Anything that signs in on your behalf must fetch a new code each time.**
   Scripts, automation and API clients that re-authenticate automatically --
   after a session is ended by an administrator, by a password change, or by
   turning on OTP enforcement -- have to read a fresh code from the
   authenticator for each login attempt. Reusing a stored code fails every
   time, and repeated failures count towards the account lockout described in
   :ref:`security_policy`.

From the CLI:

* Sign in with your Username and Password.
* Run ``enroll_otp`` and answer the prompts. The QR code is printed once.
* Use Duo Security or Google Authenticator to scan the QRCode.
* Enter the code the authenticator shows to confirm.
* Your session continues; other sessions for the account are ended. An OTP is
  required at your next login.

.. image:: images/cli-otp-qrcode.png
    :align: center

|

-------------------
Appearance / Theme
-------------------

The **My Account** page (Appearance section) selects the Web UI color mode (light or
dark). This is a per-browser display preference and does not affect other users.

.. image:: images/UI/User_Settings_Appearance.png
    :align: center
    :scale: 50%

|

--------------
Delete Account
--------------

A user can delete their own account from the **My Account** page (Delete Account
section). Deletion requires an explicit confirmation and is irreversible.

.. image:: images/UI/User_Settings_Delete.png
    :align: center
    :scale: 50%

|

.. note::
   The last administrator account cannot be removed — at least one administrator
   must always exist to manage the gateway.

.. _ssh_user_mgmt:

SSH User Management
-------------------
SSH users can be added allowing for SSH access to the eShield-Q Gateway. Every
SSH session negotiates hybrid post-quantum key exchange (X25519 + ML-KEM-768)
with clients that support it and classical ECDH with those that do not
(see :ref:`pqc_stack`).

From the Web UI:

**System -> Users & Access (SSH Users)** allows administrators to manage SSH users.

From the REST API:

* Login with an administrator user.
* To add a new SSH user: POST `name` and `public_key` to the ``/api/users/v1/ssh`` endpoint.
* To delete an SSH user: ``DELETE /api/users/v1/ssh/<username>`` endpoint.
* To get all current SSH users: Get ``/api/users/v1/ssh/all`` endpoint.

.. note::
    SSH users are independent from the password based username(s) that are used to login to the CLI and REST API.
    SSH users access the command line interface via SSH with the ``ssh -i [keyfile] [ssh_user]@[hostname]`` command.

    Once the SSH user is authenticated (using SSH public key authentication), the user must login
    via the CLI using a username + password (+ MFA if enabled).
    see :ref:`user_management`.

    It is possible to use the same username for SSH and CLI/REST API but it is not required.


Next Steps:
Configure System Security see :ref:`security_configuration`



