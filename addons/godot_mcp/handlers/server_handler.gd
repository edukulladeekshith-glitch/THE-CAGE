# Server Handler for Godot MCP
# Handles WebSocket connections from Claude Code

@tool
extends Node

var ws_server = null
var connected = false

func _ready():
    print("Godot MCP Server Handler initialized")
    setup_websocket()

func setup_websocket():
    # Godot WebSocket setup
    # In Godot 4, use WebSocketServer
    # This is a skeleton - full implementation depends on Godot version
    print("Godot MCP: WebSocket setup (skeleton)")

    # Godot 4.x example:
    # ws_server = WebSocketServer.new()
    # ws_server.listen(6505, "0.0.0.0", false, 10)
    # ws_server.connect("connection_accepted", _on_connection_accepted)
    # ws_server.connect("client_connected", _on_client_connected)
    # ws_server.connect("message_received", _on_message_received)
    # ws_server.connect("error", _on_error)
    # add_child(ws_server)

func _on_connection_accepted(result):
    print("Godot MCP: Connection accepted: %s" % result)

func _on_client_connected(client_id):
    print("Godot MCP: Client connected: %d" % client_id)
    connected = true

func _on_message_received(client_id, message):
    # Process incoming message from Claude Code
    print("Godot MCP: Message from client %d: %s" % [client_id, message])

func _on_error(error):
    print("Godot MCP: WebSocket error: %d" % error)