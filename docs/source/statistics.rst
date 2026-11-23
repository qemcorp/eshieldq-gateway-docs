.. _statistics:

Statistics
==========

The eShield-Q Gateway reports data plane and system statistics through the Web UI
**Monitoring** section (in the left navigation) and the REST API. Counter-based
views (interfaces, IPsec, errors) render as live time-series charts that poll
periodically; text views (IPsec detail, runtime) show the underlying data plane
counters directly. In the Web UI these views are grouped under **Monitoring**:
**Traffic**, **IPsec**, and **System Counters** (which collects the Hardware,
Crypto, Runtime, and Error counters on one page).

Each statistics view has a matching REST endpoint under ``/api/stats/v1`` (the
error counters use ``/api/stats/v2/errors``). The Python client exposes the same
data via ``eshieldq.gateway.client`` ``show_stats_*`` helpers.

.. _stats_interfaces:

Interface Counters
------------------

The **Monitoring -> Traffic** page charts per-interface receive/transmit rates (bytes and
packets per second) for the WAN and LAN interfaces, derived from the
interface counter history.

.. image:: images/UI/Stats_Iface.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v1/interfaces/full`` (current) and
``GET /api/stats/v1/interfaces/samples`` (time series).

.. _stats_ipsec:

IPsec Statistics
----------------

The **Monitoring -> IPsec** page (Statistics section) shows the current data plane IPsec counters — security-policy
and security-association packet/byte counts per tunnel:

.. image:: images/UI/Stats_IPsec.png
    :align: center
    :scale: 50%

|

The **Monitoring -> IPsec** page (History section) charts IPsec throughput and drop rates over time:

.. image:: images/UI/Stats_IPsec_History.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v1/ipsec`` (current),
``GET /api/stats/v1/history/ipsec`` and ``GET /api/stats/v1/history/sas``
(time series).

.. _stats_hardware:

Hardware Statistics
-------------------

The **Monitoring -> System Counters** page (Hardware section) reports NIC/hardware interface counters (per-queue and
per-interface packet/byte/error/drop counts):

.. image:: images/UI/Stats_HW.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v1/hw`` (the WAN and LAN interfaces) and
``GET /api/stats/v1/hw/<interface_role>`` (``wan`` or ``lan``).

.. _stats_crypto:

Crypto Statistics
-----------------

The **Monitoring -> System Counters** page (Crypto section) reports the data
plane crypto-engine counters (operations, offload/queue depth, and errors) used
to observe VPN cryptographic throughput. Which counters are populated depends on
the crypto engine mode the data plane is running in:

.. image:: images/UI/Stats_Crypto.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v1/crypto``.

.. _stats_runtime:

Runtime Statistics
------------------

The **Monitoring -> System Counters** page (Runtime section) reports the data plane graph-node runtime (per-node vectors,
clocks, and calls per worker thread) — useful for diagnosing where data plane CPU
time is spent:

.. image:: images/UI/Stats_Runtime.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v1/runtime``.

.. _stats_errors:

Error Counters
--------------

The **Monitoring -> System Counters** page (Errors section) reports data plane error and drop counters, including ACL
deny-drops (see :ref:`view_acl_stats`) and other packet-processing errors:

.. image:: images/UI/Stats_Errors.png
    :align: center
    :scale: 50%

|

REST API: ``GET /api/stats/v2/errors``, with a time series at
``GET /api/stats/v1/history/errors``.

Next Steps
----------
Troubleshooting using statistics see :ref:`troubleshooting`.
