app_name = "eo_theme"
app_title = "EO Theme"
app_publisher = "saifelsheikh300"
app_description = "وضعين زيادة للدارك مود: دارك فاتح ودارك بتباين أعلى"
app_email = "saifelsheikh300@users.noreply.github.com"
app_license = "mit"
app_version = "0.0.1"

app_include_css = "/assets/eo_theme/css/eo_theme.css"
app_include_js = "/assets/eo_theme/js/eo_theme.js"

# بنبعت اختيار المستخدم مع boot عشان الـJS يحط الكلاس بدري.
boot_session = "eo_theme.boot.boot_session"

fixtures = [
    {"dt": "Custom Field", "filters": [["name", "=", "User-custom_theme_variant"]]},
]
