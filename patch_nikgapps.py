import zipfile
import io

src_zip_path = "D:/Custom Rom's Stuff/Project Custom Rom Xiaomi 9A/build by me/NikGapps-core-arm64-13-20260204-signed.zip"
dst_zip_path = "D:/Custom Rom's Stuff/Project Custom Rom Xiaomi 9A/build by me/NikGapps-core-arm64-13-system.zip"

with zipfile.ZipFile(src_zip_path, 'r') as src, zipfile.ZipFile(dst_zip_path, 'w', compression=zipfile.ZIP_DEFLATED) as dst:
    for item in src.infolist():
        data = src.read(item.filename)
        
        if item.filename == "afzc/nikgapps.config":
            content = data.decode('utf-8')
            content = content.replace("InstallPartition=default", "InstallPartition=/system")
            content = content.replace("UseZipConfig=0", "UseZipConfig=1")
            data = content.encode('utf-8')
            print("Patched afzc/nikgapps.config")
            
        elif item.filename == "common/nikgapps_functions.sh":
            content = data.decode('utf-8')
            target_str = '[ -n "$PRODUCT_BLOCK" ] && overlay_partition="/product"'
            replacement = 'overlay_partition="$install_partition"'
            if target_str in content:
                content = content.replace(target_str, replacement)
                print("Patched common/nikgapps_functions.sh overlay_partition")
            else:
                print("WARNING: target_str not found in common/nikgapps_functions.sh")
            data = content.encode('utf-8')
            
        elif item.filename == "AppSet/Core/GmsCore.zip":
            # Nested zip patch
            sub_src = zipfile.ZipFile(io.BytesIO(data), 'r')
            sub_dst_bytes = io.BytesIO()
            sub_dst = zipfile.ZipFile(sub_dst_bytes, 'w', compression=zipfile.ZIP_DEFLATED)
            
            for sub_item in sub_src.infolist():
                sub_data = sub_src.read(sub_item.filename)
                if sub_item.filename == "installer.sh":
                    sub_content = sub_data.decode('utf-8')
                    sub_content = sub_content.replace("___overlay/GmsCoreOverlay.apk\n", "")
                    sub_data = sub_content.encode('utf-8')
                    print("Patched GmsCore.zip installer.sh")
                sub_dst.writestr(sub_item, sub_data)
                
            sub_dst.close()
            data = sub_dst_bytes.getvalue()
            
        dst.writestr(item, data)

print("Created", dst_zip_path)
