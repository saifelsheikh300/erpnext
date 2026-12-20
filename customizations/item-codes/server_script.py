if not doc.item_code:
    mode = frappe.db.get_single_value("Stock Settings", "custom_item_code_mode") or "Hierarchical"
    if mode == "Plain":
        row = frappe.db.sql("select max(cast(item_code as unsigned)) from tabItem where item_code regexp %s", ("^[0-9]{4}$",))
        max_serial = (row and row[0][0]) or 0
        doc.item_code = str(int(max_serial) + 1).zfill(4)
    else:
        group = doc.item_group
        codes = []
        while group and len(codes) < 2:
            code = frappe.db.get_value("Item Group", group, "custom_item_group_code")
            if code:
                codes.append(str(code).strip())
            group = frappe.db.get_value("Item Group", group, "parent_item_group")
        if codes:
            if len(codes) == 1:
                codes = [codes[0], "01"]
            prefix = codes[-1] + codes[0]
            existing = frappe.get_all("Item", filters={"item_code": ["like", prefix + "%"]}, pluck="item_code")
            max_serial = 0
            for code in existing:
                tail = str(code)[len(prefix):]
                if tail.isdigit():
                    max_serial = max(max_serial, int(tail))
            doc.item_code = prefix + str(max_serial + 1).zfill(4)
