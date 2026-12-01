# Tools

สคริปต์ Windows PowerShell 5.1 สำหรับสร้างแผนเที่ยว HTML ไฟล์เดียว

| สคริปต์ | หน้าที่ |
|---|---|
| `fetch-photos.ps1` | ดาวน์โหลดภาพจากรายการ URL ย่อเหลือกว้าง 640px แล้วแปลงเป็น base64 (JSON) |
| `legs.ps1` | คำนวณระยะทาง/เวลาขับระหว่างจุดผ่าน OSRM |
| `build-map.ps1` | วาดแผนที่ SVG สเกลจริงจากพิกัด + เส้นทางขับรถจริง (OSRM) · `-Pins` = หมุดลำดับ A, B, C |
| `build-final.ps1` | ประกอบเทมเพลต + ภาพ + แผนที่รายวัน + ป้ายลำดับ + CSS หมุดเด้ง เป็นไฟล์ HTML |
| `serve-once.ps1` | เปิดเว็บเซิร์ฟเวอร์ชั่วคราวในเครื่องไว้ทดสอบ |

## สร้างใหม่ (ตัวอย่างทริปเขาใหญ่)

```powershell
$t = "trips\2026-12-khaoyai-newyear"
# 1) ภาพ (ไม่เก็บผลลัพธ์ photos.json ไว้ในรีโปเพราะใหญ่)
.\tools\fetch-photos.ps1 -UrlsJson "$t\data\photo-urls.json" -DownloadDir "$env:TEMP\trip-photos" -OutJson "$t\build\photos.json"
# 2) แผนที่รายวัน (มีหมุด A,B,C) และแผนที่รวม
1..3 | % { powershell -File .\tools\build-map.ps1 -PointsJson "$t\data\map-points.json" -DaysJson "$t\data\map-day$_.json" -OutSvg "$t\build\map-day$_.svg" -OutLegsJson "$t\build\map-legs-day$_.json" -CacheDir "$t\build\osrm-cache" -PxPerKm 40 -Pins }
powershell -File .\tools\build-map.ps1 -PointsJson "$t\data\map-points.json" -DaysJson "$t\data\map-days.json" -OutSvg "$t\build\map.svg" -OutLegsJson "$t\build\map-legs.json" -CacheDir "$t\build\osrm-cache"
# 3) ประกอบ
powershell -File .\tools\build-final.ps1 -Template "$t\build\template.html" -PhotosJson "$t\build\photos.json" -MapSvg "$t\build\map.svg" -ScriptsDir "$t\build" -PointsJson "$t\data\map-points.json" -DaysJson "$t\data\map-days.json" -Out "$t\index.html"
```

หมายเหตุ: รันสคริปต์ด้วย `powershell -File` ในโปรเซสใหม่ (กัน TLS ของ OSRM ผิดพลาด) และสคริปต์ต้องบันทึกเป็น UTF-8 with BOM เพราะมีข้อความภาษาไทย
