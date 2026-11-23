.. _system_monitoring:

System Monitoring
=================

.. _syslog_monitoring:

Setup Syslog
------------

Syslog is used for system event logging (See :ref:`syslog_configuration`).

.. _system_endpoints:


System Monitoring (Web UI)
--------------------------

The Web UI **System** page is used to monitor overall status and to perform
system administration. The **System -> Status & Health** page (Status section) shows the state of each major
sub-system (data plane, IKE service, SSH, SecureKey crypto engine, HTTPS),
the machine ID, software version, and system time:

SSH reports whether its service is running. The SecureKey crypto indicator
reports whether a crypto log file is present; this alone does not establish
complete cryptographic health. Retrieve the crypto logs when investigating a
problem, and use the System Health section to check failed services.

.. image:: images/UI/System_Admin_Status.png
    :align: center
    :scale: 50%

|

The **System -> Status & Health** page (System Health section) reports service health — whether the system is running
cleanly and any failed or degraded services:

.. image:: images/UI/System_Health.png
    :align: center
    :scale: 50%

|

.. _hostname_config:

Hostname
--------

The system hostname is set from the **System -> Services** page (Hostname section) (or the REST
API). The hostname appears in the management TLS certificate and in log entries.

.. image:: images/UI/System_Hostname.png
    :align: center
    :scale: 50%

|

.. _system_reboot:

Reboot
------

The gateway can be rebooted from the **System -> Maintenance** page (Reboot section). A reboot is
required to complete some operations (software updates, interface role changes):

.. image:: images/UI/System_Reboot.png
    :align: center
    :scale: 50%

|

.. _system_report:

System Report
-------------

The **System -> Status & Health** page (System Report section) produces a diagnostics report summarising
security-relevant settings and open ports, useful when reporting an issue:

.. image:: images/UI/System_Report.png
    :align: center
    :scale: 50%

|

System Monitoring API
---------------------

The REST API ``/api/sys/v1/`` endpoints retrieve information about the system
state, including security-relevant information. Log in as an administrator to
access all system endpoints:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/sys/v1/status``
     - Current status of all major sub-systems
   * - ``GET /api/sys/v1/health``
     - Service health (running/failed services)
   * - ``GET /api/sys/v1/system-report``
     - Security settings and open ports
   * - ``GET /api/sys/v1/time``
     - Current system time
   * - ``GET /api/sys/v1/version``
     - System software version
   * - ``GET /api/sys/v1/machine-id``
     - Unique identifier for the machine
   * - ``GET /api/sys/v1/hostname``
     - System hostname
   * - ``POST /api/sys/v1/hostname``
     - Set the system hostname
   * - ``POST /api/sys/v1/reboot``
     - Reboot the system immediately

Software update endpoints: see :ref:`updates`.
System endpoints for TLS settings: see :ref:`tls_config`.
System endpoints for syslog settings: see :ref:`syslog_configuration`.
System endpoints for DNS: see :ref:`dns_config`.

.. _system_logs:

System Logs
-----------


The Web UI can be used to retrieve System Log Files from **Monitoring -> Logs**:

.. image:: images/UI/System_Admin_Logs.png
    :align: center
    :scale: 50%


System Logs can be retrieved using the REST API. Each log stream has its own
endpoint under ``/api/sys/v1/logs/``:

* Get a system log: ``GET /api/sys/v1/logs/<log_name>`` where ``<log_name>`` is
  one of ``audit``, ``ipsec``, ``ssh``, ``http-access``, ``rest-api``,
  ``swupdate``, ``user-auth``, ``crypto``, ``eaas``, or ``syslog-forward``.

The :ref:`audit_log` records security-relevant events.

The ``syslog-forward`` log records whether remote log forwarding is working. Read
it when a remote collector is not receiving events -- in particular after
enabling Syslog authentication, where a server certificate the gateway cannot
verify stops forwarding entirely (see
:ref:`syslog_forwarding_troubleshooting`).

.. note::
  The logs may be rotated if they grow too large and need to be trimmed.
  The default log size is 10MB, if any log is larger than 10MB it will be trimmed.

  Syslog is the most common way of logging system events and
  is recommended for production systems.

System Statistics
-----------------
System and data plane statistics (interface counters, IPsec throughput, hardware,
crypto, runtime, and error counters) are available on the **Monitoring** pages and
the ``/api/stats`` API. See :ref:`statistics`.

