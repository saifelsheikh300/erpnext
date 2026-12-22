app_name = "shipping_custody"
app_title = "Shipping & Custody"
app_publisher = "Saif"
app_description = "شركات الشحن وتسويتها + عهدة المناديب"
app_email = "saif@example.com"
app_license = "mit"

# Required apps
# ------------------
required_apps = ["frappe/erpnext"]

# Nothing is hooked globally on purpose: every accounting and stock posting is
# made by the document that owns it (Shipment, Rep Custody, Shipping Settlement),
# and each document remembers the name of what it posted. Submitting the same
# document again finds that name and posts nothing a second time.
