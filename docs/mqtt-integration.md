# MQTT integration

The MQTT integration publishes all the device data as JSON over MQTT. To receive data from your device, you need to subscribe to its MQTT topic.

## Topic
The default uplink topic is: `application/COAP/device/{{serial}}/uplink`

The placeholder *{{serial}}* is replaced with the serial number of the device (e.g., *A0000001*). For example, the data produced by the device *A0000001* will be available on the topic `application/COAP/device/A0000001/uplink`

As defined by the MQTT protocol, you can subscribe to all the devices enrolled in the driver by using the `+` wildcard:
`application/COAP/device/+/uplink`

The default uplink topic can be modified:
1. Access the driver web interface
2. Navigate to Integrations → MQTT
3. Edit the field *Uplink topic*
4. Press *Save*

Note: it is not necessary to restart the driver, the modification will take effect within 10 minutes

### Separating the devices by application
To let a client receive only its own devices, assign them to an application and add the placeholder *{{app_id}}* to the topic:
`application/COAP/{{app_id}}/device/{{serial}}/uplink`

The placeholder is replaced with the **numeric ID** of the application, not with its name. For example, if the application *pumps* has ID 7, its devices publish on `application/COAP/7/device/{{serial}}/uplink` and the client subscribes to `application/COAP/7/device/+/uplink`.

For the devices that do not belong to any application the segment is removed: their topic is `application/COAP/device/{{serial}}/uplink`.

⚠️ Adding *{{app_id}}* to an existing installation changes the topic of all the devices already assigned to an application: update the clients that receive them.

## Using an external broker
The driver comes with a built-in MQTT broker (VerneMQ) which runs as a Docker container. By default, the driver publishes the device data on the built-in broker.

Optionally, the driver can be configured to publish to an external, pre-existing MQTT broker.
To configure the external broker:
1. Access the driver web interface
2. Navigate to Integrations → MQTT
3. Select *Use external broker*
4. Fill in the required fields (*Broker URL*, *Username*, *Password*, *QoS*). The parameters are necessary for the driver to connect to the external broker.
If you specify a `mqtts://` address, the driver will publish using MQTT over TLS
5. Press *Save*

Note: it is not necessary to restart the driver, the modification will take effect within 10 minutes

## MQTT payload
The MQTT payload contains the device data, formatted as JSON

Example:
```json
{
	"protocol": 2,
	"rx_date": "2025-09-04T06:45:36+00:00",
	"hw_type": "17",
	"message_type": "rx",
	"serial": "A0000001",
	"join_date": "2025-08-01T15:20:24.000Z",
	"data": {
		...
	}
}
```

The JSON contains the following fields:
| Name	| Type | Description | 	Example  |
| ----- | ---- | ----------- | --------  |
| protocol | number | Indicates the version of the MQTT protocol. Version 2 is currently the only supported version | 2 |
| rx_date | timestamp | Date and time of the reception of the uplink by the driver, in ISO 8601 format. This may differ by a few milliseconds or seconds from the actual date and time the device sent the packet, depending mainly on the network latency | "2025-09-04T06:45:36+00:00" |
| hw_type | string | Identifies the type of device that originated the uplink. See [Supported device types](#supported-device-types) | "17" |
| message_type | string | Identifies the CoAP resource accessed by the device. It depends on the device family protocol. Common used resources include `rx` (sending data), `fota` (requesting the firmware), `ack` (sending command acknowledgement) | "rx" |
| serial | string | Serial number of the device which has transmitted the uplink | "A0000001" |
| join_date | string | Date and time of the join date, in ISO 8601 format. This is the moment the device has established the security context with the driver. It usually corresponds to the date of the last reboot of the device, or the moment the join was finally successful after one or more retries | "2025-08-01T15:20:24.000Z" |
| data | object | It contains the actual content of the device uplink. Its format depends on the family of device, please refer to the relevant device documentation. For example, refer to the [VIDI Transmitter](vidi-transmitter.md) docs for the *VIDI Transmitter* family |  |

## Supported device types
| hw_type | Device family | Description |
| ------- | ---- | ----------- |
| 14 | VIDI Transmitter | VIDI Open Close |
| 16 | VIDI Transmitter | VIDI Flow |
| 17 | VIDI Transmitter | VIDI Pressure |
| 18 | VIDI Transmitter | VIDI Temp |
| 23 | VIDI Transmitter | VIDI Level |
| 24 | VIDI Positioner | VIDI Positioner |
| 28 | VIDI PRV | VIDI PRV |
| 29 | VIDI Transmitter | VIDI Positioner with ext. antenna |
| 30 | VIDI Level | VIDI Level with submersible probe |
| 31 | VIDI Transmitter | VIDI Leak |
| 32 | VIDI Positioner | VIDI Positioner 2.0 |
| 33 | VIDI Positioner | VIDI Positioner (Hydrant Guard) |

## Scheduling downlinks
Downlinks are used to send commands and configurations to the device. Downlinks can be scheduled via web interface or programmatically, using the REST APIs or MQTT.
️️
⚠️ Given the nature of the devices, the dispatch of the command is not immediate. The commands are put in a queue by the driver and they will be sent to the device inside the response to the next transmission.

Devices configured in *always-on* mode keep a channel open towards the driver: when a downlink is scheduled and the device is reachable, the driver asks it to transmit immediately, so the command is delivered within a few seconds. If the device is not reachable at that moment, the command stays in the queue and is sent with the next transmission, as for any other device.

### Downlink states
Once created, the downlink can assume the following states:
| code | name | description |
| ---- | ---- | ----------- |
| 0 | Pending, waiting for the device to come online | This is the initial state. The downlink is in the driver queue. While it is pending, it can be canceled, either through the web interface (pressing the button *Cancel* in the column *Actions*) or via REST APIs |
| 1 | Canceled | The downlink has been removed from the queue without being sent: canceled by the user while in *Pending* state, replaced by a newer downlink setting the same parameters, or expired (see `ttl` below) |
| 2 | Sent, waiting for acknowledgement | The driver has just sent the downlink to the device and it is waiting for confirmation |
| 3 | Sent and acknowledged | The downlink has been successfully dispatched and accepted by the device |
| 4 | The command was not accepted by the device | The downlink has been successfully dispatched to the device but the content was not accepted |
| 5 | Sent but not acknowledged | The driver has sent the downlink to the device but never received confirmation. Either the downlink was lost, or the acknowledgement from the device was not received |

### Using web interface
The web interface provides a user-friendly way to select the command, configure parameters, and check the execution status.
1. Open the web interface
2. Navigate to menu **Devices**
3. Go into the target device
4. Navigate to the **Commands** tab
5. Select the desired command or configuration from the list
6. Insert the parameter, if needed. For commands, set the parameter to `1`
7. Press **Schedule command**

![Schedule command](images/schedule_command.png)

The table shows the history of the downlinks for the device, with a retention that is defined in the `compose.yaml` file (default 30 days).

The client can follow the outcome of the downlink by accessing the table.
The table shows for each downlink:
- the current state (see [Downlink states](#downlink-states))
- date and time it was inserted (scheduled)
- date and time it was dispatched to the device
- date and time it was delivered and acknowledged by the device

![Table commands](images/table_commands.png)

### Using API
Downlinks can also be scheduled using REST APIs, in order to enable automation, scalability and integration to already existing systems.

See [REST API](rest-api.md) for the base URL, how to obtain a token and an example request. The complete reference of the endpoints is available in the web interface, menu **API Docs**, in OpenAPI format.

⚠️ Note: each endpoint requires a Bearer token. Clients must include the header: `Authorization: Bearer <token>`. The token needs the *Can send downlink* permission

Commands that make sense only if executed right away (for example switching a pump on) can be scheduled with an optional `ttl` field, in seconds (from 1 to 86400, i.e. 24 hours), inside the `command` object. If the command has not been sent to the device within that time it expires: at the expiration time it is removed from the queue and the client is notified with status `1` (*Canceled*, see [Downlink states](#downlink-states)). The expiration time is computed by the driver when the request is received and is returned in the `expires_at` field of the response. Without `ttl` the command never expires.

```json
{
	"timestamp": 1792074480,
	"command": {
		"id": "0219dfb3-00a8-40e6-90ea-1f83e807e885",
		"callback": "https://example.com/callback",
		"data": "{\"pump\": 1}",
		"ttl": 120
	}
}
```

If the client provides a callback URL, the driver will notify the client with the status of the downlink.
When the downlink status changes, the driver will execute an HTTP POST request to the client callback URL.
The request body is a JSON object containing:
- command_id: client-defined downlink identifier, provided by the client at the moment of insertion
- status: new status of the downlink, see [Downlink states](#downlink-states)
- timestamp: unix timestamp (in seconds) of the event

Example:
```json
{
	"command_id": "0219dfb3-00a8-40e6-90ea-1f83e807e885",
	"status": 3,
	"timestamp": 1757077169
}
```

The HTTP callback is called once, without retries: if the client is not reachable at that moment, the notification is lost. Clients that need every status change should also use the [MQTT status events](#command-status-events).

### Using MQTT
Applications already connected to the broker can schedule downlinks by publishing on it, and receive the status of each command as MQTT events, without exposing an HTTP endpoint for the callback. Requests and events use the broker the uplinks are published on (the built-in broker, or the external broker configured in Integrations → MQTT).

The MQTT interface is disabled by default: whoever can publish on the downlink topic can send commands to the devices. Enable it only after restricting, in the broker ACL, the publish permission on the downlink topic to the applications allowed to command the devices. The ACL is effective only if the anonymous login of the broker is disabled, see [Restricting the access to the topics](installation.md#restricting-the-access-to-the-topics-acl).

| Setting | Default | Description |
| ------- | ------- | ----------- |
| `mqtt_downlink_enabled` | `0` | `1` enables the downlink requests and the status events over MQTT |
| `mqtt_topic_downlink` | `application/COAP/device/{{serial}}/downlink` | Topic of the requests. Placeholders as for the uplink topic: `{{serial}}` (required), `{{app_id}}`, `{{hw_type}}` |
| `mqtt_topic_downlink_status` | `application/COAP/device/{{serial}}/downlink/status` | Topic of the status events |

The settings are read from the `settings` table, every 10 minutes or immediately when changed through the API (`PUT /api/settings`). In databases installed before version 2.4.0 the missing rows are created, with the default values, at the first startup of the new version.

With `{{app_id}}` in the downlink topics, a request is accepted only on the topic of the application the device belongs to; otherwise it is rejected with status `1` (*Device not found*). In this way the broker ACL can restrict each client to its own application. Set both downlink topics with the same structure as the uplink topic: changing the uplink topic does not change them.

The log of the API Server shows whether the interface is active:

- enabled: `Subscribed to downlink topic application/COAP/device/+/downlink with QoS 1`
- disabled: `MQTT downlink disabled (mqtt_downlink_enabled = 0)`. Requests published in this state are ignored, without any other log line.

#### Request
Publish on the downlink topic of the device (QoS 1 recommended) the same `command` object of the REST API, without `callback`:

```json
{
	"id": "0219dfb3-00a8-40e6-90ea-1f83e807e885",
	"data": {"pump": 1},
	"ttl": 120
}
```

| Name | Type | Description |
| ---- | ---- | ----------- |
| id | string or number | Required: client-defined identifier, reported in every status event of the command |
| data | object or string | Required: the JSON payload for the device, as an object or as a JSON string |
| ttl | number | Optional, seconds (1 to 86400): see `ttl` in [Using API](#using-api) |

The driver keeps a persistent session on the broker: requests published while it is not running are processed when it starts again.

#### Command status events
For every command with an `id`, scheduled via MQTT or REST API, the driver publishes the status changes on the status topic of the device:

```json
{
	"command_id": "0219dfb3-00a8-40e6-90ea-1f83e807e885",
	"serial": "A0000001",
	"status": 0,
	"timestamp": 1757077169,
	"expected_delivery": "2026-11-24T10:01:00+01:00",
	"expires_at": "2026-11-24T10:02:00+01:00"
}
```

| status | When | Additional fields |
| ------ | ---- | ----------------- |
| `0` | MQTT request accepted and queued (REST requests get this information in the HTTP response) | `expected_delivery`, `expires_at` (with `ttl`) |
| `1` | Request rejected (invalid payload, unknown device), command expired, replaced by a newer downlink setting the same parameters, or canceled by a user (web interface or REST API) | `error`: the reason |
| `2` | Command sent to the device, waiting for the acknowledgement | |
| `3` | Command acknowledged by the device | |
| `4` | Command not accepted by the device | |

A command sent to the device (status `2`) whose acknowledgement never arrives keeps that status: the client decides how long to wait. A request without a valid `id` gets no event, since it could not be correlated.

The `id` must be unique for each command. With QoS 1 the broker can deliver the same request twice: while the command is still pending, the second copy takes the place of the first one without a status `1` event, and status `0` is published again.

## Notes about transmission scheme
When a device is activated, the security context is not established yet. For this reason, the device first connects to the network (NB-IoT or LTE-M) and executes the JOIN to the CoAP server.

In order for the JOIN to complete, the device must already be enrolled in the CoAP driver (see *Enrolling devices* part in the [First launch](first-launch.md)). If the JOIN fails, the device will retry indefinitely at the configured transmission interval.

When the JOIN is completed, the security context is established so the device can start sending data.
At first, the device sends data for three times at a 5-minute interval [^1]. These three transmissions are useful in the field to evaluate that the installation is successful. After this, the device will start transmitting at the defined interval (*tx_interval*, default 60 minutes).

[^1]: The interval is not exactly 5 minutes as the device must synchronize with its sampling interval.

