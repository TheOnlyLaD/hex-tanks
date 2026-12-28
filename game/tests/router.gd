extends Node
## A pretend home router that opens ports when asked (UPnP), for tests/router_test.gd. Change its answers with the variables.

const PORT := 5043
const SERVICE := "urn:schemas-upnp-org:service:WANIPConnection:1"

var answers := true            ## false: a router that doesn't do this at all
var outside := "9.8.7.6"       ## one from the internet: addresses kept for examples count as private
var online := true
var taken := false             ## someone else has the port that is asked for first
var refuses_all := false
var only_forever := false      ## takes no lease that ends
var open := {}                 ## port -> [inner port, seconds]
var asked := []

var _udp := PacketPeerUDP.new()
var _tcp := TCPServer.new()
var _calls := []               # [connection, what it said so far]


## False if this computer has another program on these ports.
func start() -> bool:
	var way := IP.get_local_interfaces().filter(func(i): return i.addresses.any(func(a): return a.count(".") == 3 and not a.begins_with("127.")))
	return way and _udp.bind(1900) == OK and _udp.join_multicast_group("239.255.255.250", way[0].name) == OK and _tcp.listen(PORT) == OK


func _process(_dt: float) -> void:
	while _udp.get_available_packet_count() > 0:
		var said := _udp.get_packet().get_string_from_ascii()
		if answers and said.begins_with("M-SEARCH") and "InternetGatewayDevice" in said:
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			var kind := "urn:schemas-upnp-org:device:InternetGatewayDevice:1"
			_udp.put_packet(("HTTP/1.1 200 OK\r\nST: %s\r\nUSN: uuid:1::%s\r\nEXT:\r\nLOCATION: http://%s:%d/about.xml\r\n\r\n" % [kind, kind, _udp.get_packet_ip(), PORT]).to_ascii_buffer())
	while _tcp.is_connection_available():
		_calls.append([_tcp.take_connection(), ""])
	for c in _calls.duplicate():
		c[0].poll()
		if c[0].get_available_bytes() > 0:
			c[1] += c[0].get_data(c[0].get_available_bytes())[1].get_string_from_utf8()
		var head: String = c[1].get_slice("\r\n\r\n", 0)
		var size := RegEx.create_from_string("(?i)content-length: *(\\d+)").search(head)
		if "\r\n\r\n" in c[1] and c[1].length() - head.length() - 4 >= (int(size.get_string(1)) if size else 0):
			var out := _about() if head.begins_with("GET") else _do(head, c[1].substr(head.length() + 4))
			c[0].put_data(("HTTP/1.1 %s\r\nContent-Type: text/xml\r\nConnection: close\r\nContent-Length: %d\r\n\r\n%s" % ["500 Error" if "UPnPError" in out else "200 OK", out.length(), out]).to_utf8_buffer())
			c[0].disconnect_from_host()
			_calls.erase(c)


func _about() -> String:
	var service := "<serviceList><service><serviceType>%s</serviceType><serviceId>%s</serviceId><controlURL>/%s</controlURL><eventSubURL>/e</eventSubURL><SCPDURL>/s</SCPDURL></service></serviceList>"
	var device := "<device><deviceType>urn:schemas-upnp-org:device:%s:1</deviceType>%s</device>"
	var line := device % ["WANConnectionDevice", service % [SERVICE, "b", "b"]]
	var wan := device % ["WANDevice", service % ["urn:schemas-upnp-org:service:WANCommonInterfaceConfig:1", "a", "a"] + "<deviceList>" + line + "</deviceList>"]
	return '<?xml version="1.0"?><root xmlns="urn:schemas-upnp-org:device-1-0">%s</root>' % (device % ["InternetGatewayDevice", "<deviceList>" + wan + "</deviceList>"])


func _do(head: String, body: String) -> String:
	var what := head.get_slice("#", 1).get_slice('"', 0)
	var field := func(name: String) -> String: return body.get_slice("<%s>" % name, 1).get_slice("</", 0)
	var out := ""
	asked.append(what)
	match what:
		"GetExternalIPAddress":
			out = "<NewExternalIPAddress>%s</NewExternalIPAddress>" % outside
		"GetStatusInfo":
			out = "<NewConnectionStatus>%s</NewConnectionStatus><NewLastConnectionError>ERROR_NONE</NewLastConnectionError><NewUptime>5</NewUptime>" % ("Connected" if online else "Disconnected")
		"AddPortMapping":
			var port := int(field.call("NewExternalPort"))
			var seconds := int(field.call("NewLeaseDuration"))
			if refuses_all or (taken and port == int(field.call("NewInternalPort"))):
				return _error(501 if refuses_all else 718)
			if only_forever and seconds:
				return _error(725)
			open[port] = [int(field.call("NewInternalPort")), seconds]
		"DeletePortMapping":
			if not open.erase(int(field.call("NewExternalPort"))):
				return _error(714)
	return _wrap('<u:%sResponse xmlns:u="%s">%s</u:%sResponse>' % [what, SERVICE, out, what])


func _error(code: int) -> String:
	return _wrap("<s:Fault><faultcode>s:Client</faultcode><faultstring>UPnPError</faultstring><detail><UPnPError><errorCode>%d</errorCode></UPnPError></detail></s:Fault>" % code)


func _wrap(what: String) -> String:
	return '<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body>%s</s:Body></s:Envelope>' % what
