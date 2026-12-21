extends Control

@onready var _login_edit: LineEdit = %LoginEdit
@onready var _pass_edit: LineEdit = %PassEdit
@onready var _login_btn: Button = %LoginBtn
@onready var _status: Label = %Status

@onready var _reset_panel: Panel = %ResetPanel
@onready var _reset_info: Label = %ResetInfo
@onready var _reset_email: LineEdit = %ResetEmailEdit
@onready var _send_code_btn: Button = %SendCodeBtn
@onready var _reset_code: LineEdit = %ResetCodeEdit
@onready var _verify_reset_btn: Button = %VerifyResetBtn
@onready var _new_pass: LineEdit = %NewPassEdit
@onready var _new_pass2: LineEdit = %NewPass2Edit
@onready var _change_pass_btn: Button = %ChangePassBtn
@onready var _reset_status: Label = %ResetStatus
@onready var _reset_back_btn: Button = %ResetBackBtn

var _reset_email_value := ""
var _reset_code_value := ""

func _ready() -> void:
	_login_btn.pressed.connect(_on_login)
	%RegisterBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Register.tscn"))
	%ForgotBtn.pressed.connect(_on_forgot)
	%ResendBtn.pressed.connect(_on_resend)
	_send_code_btn.pressed.connect(_on_send_code)
	_verify_reset_btn.pressed.connect(_on_verify_reset)
	_change_pass_btn.pressed.connect(_on_change_pass)
	_reset_back_btn.pressed.connect(func(): _reset_panel.visible = false)

func _set_busy(busy: bool) -> void:
	_login_btn.disabled = busy
	_login_btn.text = "Signing in..." if busy else "Sign In" 

func _on_login() -> void:
	_status.text = ""
	var id := _login_edit.text.strip_edges()
	var pw := _pass_edit.text
	if id == "" or pw == "":
		_status.add_theme_color_override("font_color", UI.DANGER)
		_status.text = "Please fill in all fields."
		return
	_set_busy(true)
	var res: Dictionary = await Api.login(id, pw)
	_set_busy(false)
	if res.ok:
		Session.set_session(res.data.get("token", ""), res.data.get("user", {}))
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
		return
	var data: Dictionary = res.data if res.data is Dictionary else {}
	if data.get("error", "") == "email_not_verified":
		_status.add_theme_color_override("font_color", UI.ACCENT)
		_status.text = "You need to verify your email. You can resend the mail below."
	else:
		_status.add_theme_color_override("font_color", UI.DANGER)
		_status.text = data.get("message", "Sign in failed.")

# ---------- Password reset (code-based, in-game) ----------
func _on_forgot() -> void:
	_reset_panel.visible = true
	_set_reset_stage("request")
	var maybe := _login_edit.text.strip_edges()
	_reset_email.text = maybe
	_reset_status.text = ""
	if maybe.contains("@"):
		await _send_reset_code(maybe)

func _on_send_code() -> void:
	await _send_reset_code(_reset_email.text.strip_edges())

func _send_reset_code(email: String) -> void:
	if not email.contains("@"):
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = "Please enter a valid email address." 
		return
	_reset_email_value = email
	_send_code_btn.disabled = true
	_send_code_btn.text = "Sending..." 
	await Api.forgot_password(email)
	_send_code_btn.disabled = false
	_send_code_btn.text = "Send Code"
	_set_reset_stage("code")
	_reset_status.add_theme_color_override("font_color", UI.OK)
	_reset_status.text = " A 6-digit code was sent to address %s." % email 

func _on_verify_reset() -> void:
	var code := _reset_code.text.strip_edges()
	if code.length() != 6:
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = "Please enter 6 digit code." 
		return
	_verify_reset_btn.disabled = true
	_verify_reset_btn.text = "Authenticating..."
	var res: Dictionary = await Api.verify_reset_code(_reset_email_value, code)
	_verify_reset_btn.disabled = false
	_verify_reset_btn.text = "Confirm Code" 
	var data: Dictionary = res.data if res.data is Dictionary else {}
	if res.ok:
		_reset_code_value = code
		_set_reset_stage("password")
		_reset_status.add_theme_color_override("font_color", UI.OK)
		_reset_status.text = "Confirmed code. Enter new password."
	else:
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = data.get("message", "The code is invalid or has expired.") 

func _on_change_pass() -> void:
	var p := _new_pass.text
	var p2 := _new_pass2.text
	if p.length() < 6:
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = "The password must be at least 6 characters long." 
		return
	if p != p2:
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = "Passwords don't match."
		return
	_change_pass_btn.disabled = true
	_change_pass_btn.text = "Saving..." 
	var res: Dictionary = await Api.reset_password(_reset_email_value, _reset_code_value, p)
	_change_pass_btn.disabled = false
	_change_pass_btn.text = "Change Password" 
	var data: Dictionary = res.data if res.data is Dictionary else {}
	if res.ok:
		_reset_panel.visible = false
		_login_edit.text = _reset_email_value
		_pass_edit.text = ""
		_status.add_theme_color_override("font_color", UI.OK)
		_status.text = "Your password has been changed. You can log in with your new password."
	else:
		_reset_status.add_theme_color_override("font_color", UI.DANGER)
		_reset_status.text = data.get("message", "The password could not be changed.")

# stage: "request" | "code" | "password"
func _set_reset_stage(stage: String) -> void:
	_reset_email.visible = stage == "request"
	_send_code_btn.visible = stage == "request"
	_reset_code.visible = stage == "code"
	_verify_reset_btn.visible = stage == "code"
	_new_pass.visible = stage == "password"
	_new_pass2.visible = stage == "password"
	_change_pass_btn.visible = stage == "password"
	match stage:
		"request":
			_reset_info.text = "Enter e-mail adress and send code"  
		"code":
			_reset_info.text = "Enter the 6-digit code sent to your email."
			_reset_code.text = ""
			_reset_code.grab_focus()
		"password":
			_reset_info.text = "Set your new password." 
			_new_pass.text = ""
			_new_pass2.text = ""
			_new_pass.grab_focus()

func _on_resend() -> void:
	var email := _login_edit.text.strip_edges()
	if not email.contains("@"):
		UI.toast(self, "First type your email in the top box.", UI.DANGER)
		return
	await Api.resend_verification(email)
	UI.toast(self, "Verification email sent (if the account exists).", UI.OK)
