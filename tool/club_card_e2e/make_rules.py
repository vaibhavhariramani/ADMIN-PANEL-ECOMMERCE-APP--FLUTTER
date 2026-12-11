import sys

s = open(sys.argv[1]).read().rstrip()
extra = """
    // EMULATOR ONLY: the admin panel's own collections.
    match /{coll}/{doc=**} {
      allow read, write: if isStaff() && !(coll in ['ClubCards', 'Users', 'Orders', 'Items', 'Products', 'Category', 'Banners', 'Notifications', 'Regions', 'Shops']);
    }
"""
i = s[: s.rfind("}")].rfind("}")
print(s[:i] + extra + s[i:])
