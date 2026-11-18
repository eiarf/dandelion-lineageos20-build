import zipfile
import io

with zipfile.ZipFile("D:/Custom Rom's Stuff/Project Custom Rom Xiaomi 9A/build by me/NikGapps-core-arm64-13-20260204-signed.zip") as z:
    with z.open('AppSet/Core/GmsCore.zip') as gms_bytes:
        with zipfile.ZipFile(io.BytesIO(gms_bytes.read())) as gms:
            for n in gms.namelist():
                print(n)
            print("--- installer.sh ---")
            print(gms.read('installer.sh').decode('utf-8'))
