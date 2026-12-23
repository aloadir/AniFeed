#!/usr/bin/env python3
"""Rebuilds Res/Roots.plist, the root certificates AniFeed carries because iOS 9 no longer gets new ones.
They are Mozilla's list, taken from the certifi package:  pip install --upgrade certifi"""
import os, plistlib, re, ssl
import certifi

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Res', 'Roots.plist')
pem = open(certifi.where()).read()
found = re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----\n?', pem, re.S)
with open(out, 'wb') as f:
    plistlib.dump([ssl.PEM_cert_to_DER_cert(c) for c in found], f, fmt=plistlib.FMT_BINARY)
print(len(found), 'certificates')
