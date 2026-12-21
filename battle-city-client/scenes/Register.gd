extends Control

@onready var _user_edit: LineEdit = %UserEdit
@onready var _email_edit: LineEdit = %EmailEdit
@onready var _pass_edit: LineEdit = %PassEdit
@onready var _pass2_edit: LineEdit = %Pass2Edit
@onready var _btn: Button = %RegisterBtn
@onready var _status: Label = %Status
@onready var _title: Label = $Card/Title
@onready var _code_edit: LineEdit = %CodeEdit
@onready var _verify_btn: Button = %VerifyBtn
@onready var _resend_btn: Button = %ResendBtn

var _pending_email := ""

func _ready() -> void:
	_btn.pressed.connect(_on_register)
	_verify_btn.pressed.connect(_on_verify)
	_resend_btn.pressed.connect(_on_resend)
	%BackBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Login.tscn"))

func _on_register() -> void:
	_status.add_theme_color_override("font_color", UI.DANGER)
	_status.text = ""
	var u := _user_edit.text.strip_edges()
	var e := _email_edit.text.strip_edges()
	var p := _pass_edit.text
	var p2 := _pass2_edit.text
	if u == "" or e == "" or p == "":
		_status.text = "Please fill in all fields."
		return
	if p != p2:
		_status.text = "Passwords do not match."
		return
	_btn.disabled = true
	_btn.text = "Creating..."
	var res: Dictionary = await Api.register(u, e, p)
	_btn.disabled = false
	_btn.text = "Create Account"
	var data: Dictionary = res.data if res.data is Dictionary else {}
	if res.ok:
		_pending_email = data.get("email", e)
		_show_verify_mode()
	else:
		_status.text = data.get("message", "Registration failed.")

func _show_verify_mode() -> void:
	_user_edit.visible = false
	_email_edit.visible = false
	_pass_edit.visible = false
	_pass2_edit.visible = false
	_btn.visible = false
	_code_edit.visible = true
	_verify_btn.visible = true
	_resend_btn.visible = true
	_title.text = "Verify Email"
	_status.add_theme_color_override("font_color", UI.OK)
	_status.text = "We sent a 6-digit code to address %s. Enter the code." % _pending_email 
	_code_edit.grab_focus()

func _on_verify() -> void:
	var code := _code_edit.text.strip_edges()
	if code.length() != 6:
		_status.add_theme_color_override("font_color", UI.DANGER)
		_status.text = "Please enter 6 digit code." 
		return
	_verify_btn.disabled = true
	_verify_btn.text = "Authenticating..."
	var res: Dictionary = await Api.verify_email(_pending_email, code)
	_verify_btn.disabled = false
	_verify_btn.text = "Validate"
	var data: Dictionary = res.data if res.data is Dictionary else {}
	if res.ok:
		Session.set_session(data.get("token", ""), data.get("user", {}))
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	else:
		_status.add_theme_color_override("font_color", UI.DANGER)
		_status.text = data.get("message", "The code is invalid or has expired.")  

func _on_resend() -> void:
	await Api.resend_verification(_pending_email) 
	UI.toast(self, "Send new code.", UI.OK)
