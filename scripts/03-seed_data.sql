USE `coap_server`;

INSERT INTO `device_types` VALUES ('14','VIDI Open Close'),('16','VIDI Flow'),('17','VIDI Pressure'),('18','VIDI Temp'),('23','VIDI Level'),('24','VIDI Positioner'),('28','VIDI PRV Controller'),('29','VIDI Positioner with ext. antenna'),('30','VIDI Level with submersible probe'),('31','VIDI Leak'),('32','VIDI Positioner 2.0'),('33','VIDI Hydrant Guard'),('34','VIDI Solar'),('35','VIDI Multi');

INSERT INTO `hardware_types` VALUES ('PRV_0','VIDI PRV Controller ver 2025'),('TR2_0','VIDI Transmitter 2.0 ver 2024'),('TR3_0','VIDI Transmitter 3.0 ver 2026'),('POS2_0','VIDI Positioner 2.0 ver 2026'),('POS2_1','VIDI Positioner 2.0 ver oct. 2026'),('SOL_0','VIDI Solar/Multi');

INSERT INTO `settings` VALUES (1,'use_local_broker','1'),(2,'mqtt_broker','192.168.1.1'),(3,'mqtt_username','vidimqtt'),(4,'mqtt_password','vidimqtt'),(5,'mqtt_qos','1'),(6,'mqtt_topic_uplink','application/COAP/{{app_id}}/device/{{serial}}/uplink'),(7,'mqtt_downlink_enabled','0'),(8,'mqtt_topic_downlink','application/COAP/{{app_id}}/device/{{serial}}/downlink'),(9,'mqtt_topic_downlink_status','application/COAP/{{app_id}}/device/{{serial}}/downlink/status');

INSERT INTO `users` (`username`,`password`,`is_admin`,`can_read_devices`,`can_write_devices`,`can_send_downlink`) VALUES ('admin','$2a$10$3mQ2F9owX3VEeOaiweyNpuNELcC7OaERlhIS4QUsk0UZlCXFww5tq',1,1,1,1);

