app_name = "restore_app"
app_title = "Restore App"
app_publisher = "saifelsheikh300"
app_description = "استرجاع نسخة احتياطية من داخل ERPNext"
app_email = "saifelsheikh300@users.noreply.github.com"
app_license = "mit"
app_version = "0.0.1"

after_install = "restore_app.setup.after_install"
after_migrate = "restore_app.setup.after_migrate"

fixtures = [
    {"dt": "Workspace", "filters": [["name", "=", "النسخ الاحتياطية"]]}
]
