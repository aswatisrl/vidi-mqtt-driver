# Installation

This section describes how to install the VIDI MQTT Driver with Docker Compose. Although Docker is a cross-platform containerization software, the present guide shows the installation commands for a Linux host, as this is the most common scenario.

### Docker Compose
Docker Compose makes it possible to configure and run multiple Docker containers at once using the `compose.yml` file.
The driver consists of the following containers:

- **mysql**: MySQL database server, used to store device configurations and frame logs
- **vernemq**: MQTT broker, used for async communication between services
- **api-server**: API Server, the engine of the driver
- **coap-gateway**: CoAP gateway based on the Open Source project [Californium](https://eclipse.dev/californium)
- **coap-monitor**: Manages background tasks, such as log writing and data cleanup
- **frontend**: Web frontend for configuration of the driver and API documentation
- **redis**: in-memory key–value database, cache and message broker
- **ntp**: NTP server used to provide synchronization service to the field devices

### Requirements
Before you continue, please make sure that you have Docker and Compose installed. Please refer to https://docs.docker.com/get-docker/ for documentation on how to install Docker.

The Docker images are published for both `linux/amd64` and `linux/arm64`, so either architecture can be used.

The hardware specifications mainly depend on the number of devices and the sampling/transmission rates. Anyway, a minimum recommendation is:
- 2 vCPU
- 4 GB RAM
- 20 GB storage

The following network ports must be open in your firewall:

| Port | Protocol | Direction | Description |
|------|----------|-----------|-------------|
| 5683 | UDP | Device → Driver | CoAP communication |
| 123  | UDP | Device → Driver | NTP time synchronization ¹ |
| 1883 | TCP | Client → Driver | MQTT broker |
| 80   | TCP | Client → Driver | Web frontend and API |

> ¹ NTP is used as backup in case the device is not able to sync time from the mobile network

The host running the driver must also be able to reach the following domains over HTTPS (outbound TCP 443):

| Domain | Description |
|--------|-------------|
| `cr.asw-ati.com` | ASW-ATI Container Registry, used to pull the driver images for installation and updates |
| `registry-1.docker.io` | Docker Hub Container Registry, used to pull third-party images (MySQL, VerneMQ, Redis, NTP) for installation and updates |
| `auth.docker.io` | Docker Hub authentication, issues the tokens required to pull from `registry-1.docker.io` |
| `production.cloudflare.docker.com` | Docker Hub CDN, serves the image layers of the third-party images |
| `vidimanager.asw-ati.com` | Online license validation and firmware download for FOTA updates ² |

> ² Not required if you use a `LICENSE_TOKEN` and the local firmware repository (`FIRMWARE_REPO=local`), see [Preliminary configuration](#preliminary-configuration)

During the setup you will also need a valid license and the credentials for pulling the images from the Container Registry. Please contact your sales representative or authorized reseller to obtain them.

### Login to the container repository
The containers are hosted in ASW-ATI Container Registry. By issuing the `docker compose up` command, Docker will try to pull the images from the registry. Since the repository is not publicly accessible, you need a valid username (*CR_USERNAME*) and password (*CR_PASSWORD*) to pull the Docker images.

Open a console on the host machine (the one that will run the containers) and run the command:

```console
echo <CR_PASSWORD> | docker login cr.asw-ati.com -u '<CR_USERNAME>' --password-stdin
```

You should see the following output:

`Login Succeeded`

### Compose repository
We provide a repository with the default Docker Compose file. This repository can be found at https://github.com/aswatisrl/vidi-mqtt-driver

To clone this repository, open a console on the host (the machine that will run the driver) and execute the following command:

```console
cd /opt
git clone https://github.com/aswatisrl/vidi-mqtt-driver
```

### Installation package
As the result of the `git clone` command, you should now have in the folder /opt/vidi-mqtt-driver the following:

- **scripts**: it contains MySQL database initialization scripts
- **compose.yaml**: Docker Compose file
- **dump_db.sh**: script to execute a daily backup copy of the database (optional - see Backup section in [First launch](first-launch.md))

When the service is started for the first time, Docker will create the following empty folders that will be mounted on the containers:
- **db_data**: will contain the data of the MySQL database
- **logs-apiserver**: will contain the logs of the API Server
- **logs-gateway**: will contain the logs of the CoAP Gateway

### Preliminary configuration
Before launching Docker Compose for the first time, it is necessary to edit the configuration. Open the file `compose.yaml` with a text editor and edit the following:

#### Service `mysql`
- Replace `<MYSQL_ROOT_PASSWORD>` with a strong password. Please use lowercase and uppercase letters, numbers and special characters. This is the password for the `root` user, which will be needed only for database management.
- Replace `<MYSQL_USER_PASSWORD>` with a strong password. Please use lowercase and uppercase letters, numbers and special characters. This is the password for the `copauser` user, which will be needed by the `api-server` and `coap-monitor` services.

#### Service `vernemq`
According to the default configuration, the VerneMQ MQTT broker is started with the `ALLOW_ANONYMOUS` flag, meaning that the broker is accepting connections from anonymous clients. It's possible to disable the anonymous login by editing the line to `DOCKER_VERNEMQ_ALLOW_ANONYMOUS=off`
In this case, it's necessary to add users and passwords as environment variables by adding to the compose file:
` - DOCKER_VERNEMQ_USER_<USERNAME>='password'`
where `<USERNAME>` is the username you want to use.
This can be done as many times as necessary to create the users you want. The usernames will always be created in lowercase.
Be aware that you will need at least one user for the API Server, one user for CoAP Gateway and one user for your application.
Example:
```
vernemq:
  ...
  environment:
    ...
    - DOCKER_VERNEMQ_USER_apiserver=password1
    - DOCKER_VERNEMQ_USER_gateway=password2
    - DOCKER_VERNEMQ_USER_appuser=password3
```
⚠️ If the password contains a `=` character, make sure to enclose it in double quotes.

##### Restricting the access to the topics (ACL)
This configuration is optional. By default the anonymous login is enabled and no access rule is applied: every client of the broker can publish and subscribe to all the topics, including the ones used internally by the driver. You can restrict the access at any time, also after the installation.

The file `vernemq_acl/vmq.acl` contains the access rules for the following users. It has no effect until you enable it in the compose file, as described below.

| User | Permissions |
| ---- | ----------- |
| `apiserver` | All the topics |
| `gateway` | Only the internal topics used by the CoAP Gateway |
| `appuser` | Example of a user for your application: it receives the data of all the devices and cannot send downlinks |

Use the username you prefer (in lowercase) for your application, both in `vmq.acl` and in the compose file. If you have more than one application, create a user for each one by repeating its section in `vmq.acl`. Several clients can share the same user, as long as each one has its own client ID.

If your application schedules [downlinks over MQTT](mqtt-integration.md#using-mqtt), it also needs the permission to publish on the downlink topic. The file contains the lines to enable, for all the devices or only for the devices of one application (see [Separating the devices by application](mqtt-integration.md#separating-the-devices-by-application)).

If you changed the default MQTT topics, update the rules accordingly.

⚠️ The rules protect the devices only if the anonymous login is disabled: otherwise the broker does not check the passwords, and a client can connect with the name of any user.

On a new installation, with no clients connected yet, only steps 3, 4 and 5 are needed, and they can be done together before the first start. On a running installation, proceed in this order to avoid disconnecting the clients:

1. List the connected clients: `docker exec vernemq vmq-admin session show --client_id --user --peer_host --is_online --limit=10000`. The clients with `is_online` *true* and `user` *null* are connected without a username. For the clients that are not connected (`is_online` *false*) the user is always *null*.
2. Update the CoAP Gateway: up to version 1.5.6 it does not send the credentials to the broker, and it cannot connect when the anonymous login is disabled.
3. Set username and password in `api-server`, `coap-gateway` and in all the other clients. While the anonymous login is enabled, the passwords are not checked.
4. In the *vernemq* service, uncomment the lines of the `vernemq_acl` volume, of the ACL file and of the users, and set the passwords. Leave `DOCKER_VERNEMQ_ALLOW_ANONYMOUS=on` and run `docker compose up -d`. The rules are already applied, so a client using a topic not allowed shows up now. For example, the user `appuser` cannot subscribe to `#`, only to topics under `application/COAP/`.
5. Set `DOCKER_VERNEMQ_ALLOW_ANONYMOUS=off` and run `docker compose up -d`. The clients rejected by the broker are listed, with client ID and IP address, by `docker compose logs vernemq | grep "can't authenticate client"`. To go back, set the value to `on`.

⚠️ Do not use `docker compose down` in these steps: the messages waiting for the disconnected clients would be lost.

The changes to `vmq.acl` are applied within 10 seconds, without restarting the broker. Subscriptions that are already active are not revoked. The file must have LF line endings.

#### Service `api-server`
- Replace `<MYSQL_USER_PASSWORD>` with the password specified in the *mysql* service.
- Replace `<JWT_SECRET_KEY>` with a key of your choice, UTF-8 encoded. We recommend at least 32 characters. This key is used by the API Server to sign and verify the JSON Web Tokens. You can generate a valid key using the openssl utility available on a Linux console:
```
openssl rand -base64 32
```
- Replace `<ED25519_PRIVATE_KEY>` with an Ed25519 private key, provided as the raw 32-byte key encoded in Base64. This key is used by the API Server to sign the tokens downloaded by the mobile app, which the app needs in order to communicate with the BLE devices. The corresponding public key is exposed through the API. If the key is not set, the tokens cannot be generated and the mobile app will not be able to communicate with the BLE devices. You can generate a valid key using the openssl utility available on a Linux console:
```
openssl rand -base64 32
```
  ⚠️ Keep this key secret. If you change it, the tokens already downloaded by the mobile apps will no longer be valid and must be downloaded again.
- Replace `<BASE_URL>` with the public URL used to reach the Driver (e.g. `https://vidi.example.com`), without the trailing slash. This URL is used by the API Server to build the registration links (and the related QR codes) for the mobile devices, so it must be reachable by the smartphones: do not use `localhost` or `127.0.0.1`. If the value is wrong, the QR codes shown in the web interface will not work on the smartphones. At startup, the API Server writes a warning in its log if `BASE_URL` is not set, still contains the placeholder or points to a local address.
- If you disabled anonymous login in the *vernemq* service, set the `MQTT_USERNAME` and `MQTT_PASSWORD` environment variables with the username and password you specified.
- The default repository for the device firmware is:

  `https://vidimanager.asw-ati.com/api/fota/`


  Using this repository ensures that devices always receive the latest firmware version when performing a FOTA (Firmware Over-The-Air) update. However, if your IT architecture does not allow outbound Internet traffic, you can use a local firmware repository. In this case, you will need to populate manually the repository for each new firmware release (access the web interface and select `Firmware` from the side bar). If you need to use the local repository, either remove the `FIRMWARE_REPO` variable or set it to local.
Example:
  ```
  - FIRMWARE_REPO=local
  ```
- This software requires a valid license in order to function. Without a license, the application will not operate. You need to provide either a `LICENSE_TOKEN` or a `LICENSE_KEY`.
- If you own a `LICENSE_TOKEN`, replace `<LICENSE_TOKEN>` with your token. Remove the line with `LICENSE_KEY`. The software will operate for the duration of the token's validity. Before the token expires, make sure to obtain a new one from your sales representative, update the value and restart the container with `docker compose up -d`
- If you own a `LICENSE_KEY`, replace `<LICENSE_KEY>` with your license key. Remove the line with `LICENSE_TOKEN`. The software uses an online license server to make sure your license is valid. Once per day, the application contacts the license server. If the license is valid, the server issues a token that remains valid for 7 days. Make sure your system has internet access and that no firewall rules are blocking outbound HTTPS traffic (port 443) to the license server. The following information is transmitted daily to the license server:
    - The license key
    - The version of the running containers
    - A list of the serial numbers of the devices currently enrolled in the Driver. The list is necessary to prevent unauthorized use of the software

  No other information — such as user data, device payloads, or metadata (e.g., notes, firmware versions, operators, keys) — is transmitted to the license server.
- At startup, the API Server checks the configuration and writes a warning in its log (without showing the secret values) if:
    - `BASE_URL` is not set, still contains the placeholder or points to a local address
    - `DB_PASSWORD` still contains the `<MYSQL_USER_PASSWORD>` placeholder
    - `JWT_PRIVATE_KEY` is not set, still contains the placeholder or is shorter than 32 characters
    - `ED25519_PRIVATE_KEY` is not set, still contains the placeholder or is not a 32-byte key encoded in Base64
    - neither `LICENSE_TOKEN` nor `LICENSE_KEY` is set, or the one in use still contains the placeholder. Note that `LICENSE_TOKEN` takes precedence: if you use a `LICENSE_KEY`, the `LICENSE_TOKEN` line must be removed

  The API Server starts anyway: check the log after the first start with `docker compose logs api-server`.

  At startup, if the application cannot reach the license server, it keeps using the last valid token. If there is no valid token (for example on the first startup), it stops after 60 seconds. During the daily validation of the license, if the software cannot contact the license server (for example, due to network issues), it will keep using the last valid token. If the problem persists and the license cannot be validated before the token expires (7 days) the software will stop working.


#### Service `coap-monitor`
- Replace `<MYSQL_USER_PASSWORD>` with the password you specified in the service *mysql*
- Optionally, edit the `DATA_RETENTION` environment variable with desired retention for the uplink and downlink records in the database. The retention is expressed in days. Default is 30 days
- For `FIRMWARE_REPO`, the same rules described above for the `api-server` service apply

#### Service `coap-gateway`
In case you disabled the anonymous login in the service *vernemq*, populate the `MQTT_USERNAME` and `MQTT_PASSWORD` environment variables with the username and password you specified above. This requires a CoAP Gateway version later than 1.5.6: the previous versions ignore the two variables.

### Next steps
Once the configuration is complete, continue with [First launch](first-launch.md) to start the driver for the first time.

