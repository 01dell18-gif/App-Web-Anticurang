@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
title Push Portal Ujian Anticurang ke Google Apps Script Baru
cd /d "%~dp0"

:HEADER
cls
echo ============================================================================
echo   WIZARD PUSH & DEPLOY KE GOOGLE APPS SCRIPT BARU
echo   Sistem Portal Ujian Anticurang v3.5
echo ============================================================================
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 1: CEK PRASYARAT
:: ----------------------------------------------------------------------------
echo [TAHAP 1/8] Memeriksa prasyarat sistem dan berkas proyek...
where node >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Node.js belum terpasang atau tidak terdaftar di PATH.
    echo         Clasp CLI membutuhkan Node.js agar dapat melakukan push ke Apps Script.
    echo.
    set /p "OPEN_NODE=Buka halaman unduhan Node.js (https://nodejs.org/) sekarang? [Y/T] (default Y): "
    if /i "!OPEN_NODE!"=="" set "OPEN_NODE=Y"
    if /i "!OPEN_NODE!"=="Y" start "" "https://nodejs.org/"
    echo.
    echo Silakan pasang Node.js terlebih dahulu lalu jalankan ulang file CMD ini.
    pause
    exit /b 1
)

where npx.cmd >nul 2>&1
if errorlevel 1 (
    echo [ERROR] npx.cmd tidak ditemukan. Pastikan instalasi Node.js & npm lengkap.
    pause
    exit /b 1
)

where powershell >nul 2>&1
if errorlevel 1 (
    echo [ERROR] PowerShell tidak tersedia pada sistem Windows ini.
    pause
    exit /b 1
)

if not exist "Code.gs" (
    echo [ERROR] File Code.gs tidak ditemukan di folder:
    echo         "%~dp0"
    echo Pastikan file CMD ini dijalankan dari folder proyek aplikasi.
    pause
    exit /b 1
)

if not exist "appsscript.json" (
    echo [ERROR] File appsscript.json tidak ditemukan di folder proyek!
    pause
    exit /b 1
)

for /f "tokens=*" %%v in ('node -v 2^>nul') do set "NODE_VER=%%v"
echo   [OK] Node.js terdeteksi (!NODE_VER!)
echo   [OK] Berkas proyek utama lengkap.
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 2: INPUT LINK / ID GOOGLE SPREADSHEET BARU
:: ----------------------------------------------------------------------------
:ASK_SPREADSHEET
echo [TAHAP 2/8] Masukkan Link atau ID Database Google Spreadsheet Baru
echo   Contoh Link : https://docs.google.com/spreadsheets/d/1AbCdEfGhIjKlMnOpQrStUvWxYz.../edit
echo   Atau ID saja: 1AbCdEfGhIjKlMnOpQrStUvWxYz...
echo.
set "SS_INPUT="
set /p "SS_INPUT=Tempel Link / ID Spreadsheet baru: "

if "!SS_INPUT!"=="" (
    echo   [!] Input tidak boleh kosong. Silakan coba lagi.
    echo.
    goto ASK_SPREADSHEET
)

set "NEW_SS_ID="
for /f "usebackq delims=" %%r in (`powershell -NoProfile -Command "$v=$env:SS_INPUT; if($null -eq $v){$v=''}; $v=$v.Trim(); if($v -match '/spreadsheets/d/([a-zA-Z0-9_-]{20,})'){ $matches[1] } elseif($v -match '^[a-zA-Z0-9_-]{20,}$'){ $v } else { '' }"`) do set "NEW_SS_ID=%%r"

if "!NEW_SS_ID!"=="" (
    echo   [ERROR] Format Link atau ID Spreadsheet tidak valid.
    echo           Pastikan URL mengandung "/spreadsheets/d/<ID>" atau berupa ID minimal 20 karakter.
    echo.
    goto ASK_SPREADSHEET
)
echo   [OK] ID Spreadsheet terdeteksi: !NEW_SS_ID!
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 3: INPUT LINK / ID GOOGLE APPS SCRIPT BARU
:: ----------------------------------------------------------------------------
:ASK_SCRIPT
echo [TAHAP 3/8] Masukkan Link atau ID Proyek Google Apps Script Baru
echo   Panduan singkat:
echo     1. Buka file Google Spreadsheet baru Anda di browser.
echo     2. Klik menu: Ekstensi - Apps Script (atau buat project baru di script.google.com).
echo     3. Salin link pada address bar browser (mengandung /projects/.../edit).
echo.
set "GAS_INPUT="
set /p "GAS_INPUT=Tempel Link / ID Apps Script baru: "

if "!GAS_INPUT!"=="" (
    echo   [!] Input tidak boleh kosong. Silakan coba lagi.
    echo.
    goto ASK_SCRIPT
)

set "GAS_STATUS="
set "NEW_SCRIPT_ID="
for /f "usebackq tokens=1,2 delims=|" %%a in (`powershell -NoProfile -Command "$v=$env:GAS_INPUT; if($null -eq $v){$v=''}; $v=$v.Trim(); if($v -match '/macros/s/'){ 'ERR_MACRO|' } elseif($v -match '(?:/projects/|/d/)([a-zA-Z0-9_-]{20,})'){ 'OK|' + $matches[1] } elseif($v -match '^[a-zA-Z0-9_-]{20,}$'){ 'OK|' + $v } else { 'ERR_FMT|' }"`) do (
    set "GAS_STATUS=%%a"
    set "NEW_SCRIPT_ID=%%b"
)

if "!GAS_STATUS!"=="ERR_MACRO" (
    echo   [ERROR] Anda memasukkan link Deployment Web App (/macros/s/.../exec^).
    echo           Yang dibutuhkan adalah link Editor Proyek Apps Script (/projects/.../edit^) atau Script ID.
    echo.
    goto ASK_SCRIPT
)

if not "!GAS_STATUS!"=="OK" (
    echo   [ERROR] Format Link atau Script ID Apps Script tidak valid.
    echo.
    goto ASK_SCRIPT
)

if "!NEW_SCRIPT_ID!"=="" (
    echo   [ERROR] Script ID gagal diekstrak. Silakan periksa kembali link Anda.
    echo.
    goto ASK_SCRIPT
)
echo   [OK] Script ID terdeteksi: !NEW_SCRIPT_ID!
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 4: AKTIVASI IZIN GOOGLE APPS SCRIPT API
:: ----------------------------------------------------------------------------
echo [TAHAP 4/8] Izin Akses Google Apps Script API
echo   Agar proses push via Clasp tidak ditolak Google, fitur "Google Apps Script API"
echo   pada akun Google pemilik proyek harus dalam kondisi ON (Aktif).
echo.
set "OPEN_API="
set /p "OPEN_API=Buka halaman pengaturan Google Apps Script API di browser? [Y/T] (default Y): "
if /i "!OPEN_API!"=="" set "OPEN_API=Y"
if /i "!OPEN_API!"=="Y" (
    echo   Membuka https://script.google.com/home/usersettings ...
    start "" "https://script.google.com/home/usersettings"
    echo.
    echo   Silakan pastikan toggle "Google Apps Script API" sudah berstatus ON di browser.
    pause
)
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 5: AUTENTIKASI AKUN GOOGLE (CLASP OAUTH)
:: ----------------------------------------------------------------------------
echo [TAHAP 5/8] Pemeriksaan Login Akun Google (Clasp OAuth)
if exist "%USERPROFILE%\.clasprc.json" (
    echo   [INFO] Sesi login Clasp ditemukan di: "%USERPROFILE%\.clasprc.json"
    echo          Pastikan akun yang login sama dengan pemilik Spreadsheet dan Apps Script baru.
    echo.
    echo   Pilih tindakan:
    echo     [1] Lanjut gunakan sesi akun Google saat ini (default)
    echo     [2] Logout dan login ulang dengan akun Google lain
    set "AUTH_CHOICE="
    set /p "AUTH_CHOICE=Pilihan Anda [1/2]: "
    if "!AUTH_CHOICE!"=="2" (
        echo   Menjalankan logout dan login ulang Clasp...
        call npx.cmd --yes @google/clasp logout
        call npx.cmd --yes @google/clasp login
    )
) else (
    echo   [INFO] Belum ada sesi login Clasp. Browser akan dibuka untuk login akun Google.
    echo          Setujui seluruh izin akses Apps Script API yang diminta Google.
    pause
    call npx.cmd --yes @google/clasp login
)

if not exist "%USERPROFILE%\.clasprc.json" (
    echo   [ERROR] Autentikasi gagal atau dibatalkan (.clasprc.json tidak ditemukan).
    pause
    exit /b 1
)
echo   [OK] Sesi akun Google Clasp siap digunakan.
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 6: KONFIRMASI & PERBARUI KONFIGURASI LOKAL
:: ----------------------------------------------------------------------------
echo [TAHAP 6/8] Ringkasan Target Konfigurasi
echo   ========================================================================
echo   Database Spreadsheet ID : !NEW_SS_ID!
echo   Target Script ID        : !NEW_SCRIPT_ID!
echo   ========================================================================
echo   Catatan: Script ini akan memperbarui file lokal .clasp.json dan Code.gs
echo            (SPREADSHEET_ID diperbarui, FIXED_DEPLOY_URL direset ke kosong).
echo.
set "CONFIRM_APPLY="
set /p "CONFIRM_APPLY=Lanjutkan memperbarui konfigurasi & push file? [Y/T] (default Y): "
if /i "!CONFIRM_APPLY!"=="" set "CONFIRM_APPLY=Y"
if /i not "!CONFIRM_APPLY!"=="Y" (
    echo   Proses dibatalkan oleh pengguna. Tidak ada berkas yang diubah.
    pause
    exit /b 0
)

echo.
echo   Memperbarui .clasp.json, .claspignore, dan Code.gs (UTF-8 tanpa BOM)...
powershell -NoProfile -Command "$utf8NoBom = New-Object System.Text.UTF8Encoding($false); $claspObj = [ordered]@{ scriptId = $env:NEW_SCRIPT_ID; rootDir = '.' }; $claspJson = ($claspObj | ConvertTo-Json -Depth 2) + [Environment]::NewLine; [System.IO.File]::WriteAllText((Join-Path $PWD '.clasp.json'), $claspJson, $utf8NoBom); if (-not (Test-Path '.claspignore')) { $ignoreLines = @('**/*', '!appsscript.json', '!Code.gs', '!StyleCSS.html', '!Sidebar.html', '!Header.html', '!AppJS.html', '!Portal.html', '!Monitoring.html', '!Laporan.html', '!KelolaSoal.html', '!DataMapel.html', '!DataMurid.html', '!Pengaturan.html') -join [Environment]::NewLine; [System.IO.File]::WriteAllText((Join-Path $PWD '.claspignore'), $ignoreLines, $utf8NoBom); }; $codePath = Join-Path $PWD 'Code.gs'; $code = [System.IO.File]::ReadAllText($codePath, [System.Text.Encoding]::UTF8); $code = [regex]::Replace($code, '(\*\s*Spreadsheet Database:\s*)[^\r\n]+', ('${1}' + $env:NEW_SS_ID)); $code = [regex]::Replace($code, '(const\s+SPREADSHEET_ID\s*=\s*[''\"])[^''\"]*([''\"]\s*;)', ('${1}' + $env:NEW_SS_ID + '${2}')); $code = [regex]::Replace($code, '(const\s+FIXED_DEPLOY_URL\s*=\s*[''\"])[^''\"]*([''\"]\s*;)', '${1}${2}'); [System.IO.File]::WriteAllText($codePath, $code, $utf8NoBom);"
if errorlevel 1 (
    echo   [ERROR] Gagal memperbarui konfigurasi lokal.
    pause
    exit /b 1
)
echo   [OK] Konfigurasi .clasp.json dan Code.gs berhasil diperbarui.
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 7: PUSH FILE KE GOOGLE APPS SCRIPT BARU
:: ----------------------------------------------------------------------------
:DO_PUSH
echo [TAHAP 7/8] Mengunggah seluruh file aplikasi ke Google Apps Script...
call npx.cmd --yes @google/clasp push -f
if errorlevel 1 (
    echo.
    echo   [ERROR] Push ke Google Apps Script GAGAL!
    echo   Penyebab umum:
    echo     - Toggle "Google Apps Script API" belum diaktifkan (ON).
    echo     - Akun Google login Clasp tidak memiliki akses Editor ke Script ID target.
    echo     - Koneksi internet terputus / token OAuth kadaluarsa.
    echo.
    echo   Menu Pemulihan:
    echo     [1] Buka halaman Google Apps Script API Settings lalu coba push ulang
    echo     [2] Login ulang akun Google (clasp logout ^& login) lalu coba push ulang
    echo     [3] Coba push ulang langsung
    echo     [4] Keluar
    set "RETRY_CHOICE="
    set /p "RETRY_CHOICE=Pilihan Anda [1/2/3/4]: "
    if "!RETRY_CHOICE!"=="1" (
        start "" "https://script.google.com/home/usersettings"
        echo   Aktifkan Google Apps Script API di browser, lalu tekan sembarang tombol.
        pause
        goto DO_PUSH
    )
    if "!RETRY_CHOICE!"=="2" (
        call npx.cmd --yes @google/clasp logout
        call npx.cmd --yes @google/clasp login
        goto DO_PUSH
    )
    if "!RETRY_CHOICE!"=="3" goto DO_PUSH
    exit /b 1
)
echo.
echo   [OK] Seluruh 13 berkas aplikasi berhasil di-push ke Google Apps Script baru!
echo.

:: ----------------------------------------------------------------------------
:: TAHAP 8: DEPLOY WEB APP & INISIALISASI DATABASE
:: ----------------------------------------------------------------------------
echo [TAHAP 8/8] Deployment Web App Baru
set "DO_DEPLOY="
set /p "DO_DEPLOY=Buat Deployment Web App baru otomatis sekarang via Clasp? [Y/T] (default Y): "
if /i "!DO_DEPLOY!"=="" set "DO_DEPLOY=Y"

set "NEW_DEPLOY_ID="
if /i "!DO_DEPLOY!"=="Y" (
    echo.
    echo   Membuat deployment Web App baru...
    set "DEPLOY_TMP=%TEMP%\clasp_deploy_%RANDOM%.txt"
    call npx.cmd --yes @google/clasp deploy -d "Deploy Awal Portal Ujian Anticurang v3.5" > "!DEPLOY_TMP!" 2>&1
    type "!DEPLOY_TMP!"
    for /f "usebackq delims=" %%d in (`powershell -NoProfile -Command "$txt = Get-Content -Raw -Path $env:DEPLOY_TMP; if($txt -match '(AKfycb[a-zA-Z0-9_-]+)'){ $matches[1] } else { '' }"`) do set "NEW_DEPLOY_ID=%%d"
    del /q "!DEPLOY_TMP!" >nul 2>&1

    if not "!NEW_DEPLOY_ID!"=="" (
        set "NEW_EXEC_URL=https://script.google.com/macros/s/!NEW_DEPLOY_ID!/exec"
        echo.
        echo   [OK] Deployment berhasil dibuat!
        echo   Menyimpan FIXED_DEPLOY_URL ke Code.gs dan melakukan push sinkronisasi...
        powershell -NoProfile -Command "$utf8NoBom = New-Object System.Text.UTF8Encoding($false); $codePath = Join-Path $PWD 'Code.gs'; $code = [System.IO.File]::ReadAllText($codePath, [System.Text.Encoding]::UTF8); $code = [regex]::Replace($code, '(const\s+FIXED_DEPLOY_URL\s*=\s*[''\"])[^''\"]*([''\"]\s*;)', ('${1}' + $env:NEW_EXEC_URL + '${2}')); [System.IO.File]::WriteAllText($codePath, $code, $utf8NoBom);"
        call npx.cmd --yes @google/clasp push -f
        echo.
        echo   ========================================================================
        echo   LINK WEB APP BARU ANDA:
        echo     Portal Siswa    : !NEW_EXEC_URL!
        echo     Dashboard Admin : !NEW_EXEC_URL!?page=admin
        echo     PIN Admin Awal  : 123456   ^|   PIN Pengawas Awal : 654321
        echo   ========================================================================
    ) else (
        echo.
        echo   [INFO] Deployment CLI tidak mengembalikan Deployment ID otomatis.
        echo          Anda dapat membuat deployment langsung dari Editor Apps Script:
        echo          Klik Terapkan (Deploy) - Deployment baru - Aplikasi web (Siapa saja).
    )
)

echo.
echo   LANGKAH PENTING TERAKHIR (WAJIB DILAKUKAN DI EDITOR APPS SCRIPT):
echo     1. Buka Editor Apps Script proyek baru Anda.
echo     2. Pada dropdown fungsi di toolbar atas, pilih: initializeSpreadsheetStructure
echo     3. Klik tombol "Jalankan" (Run) dan setujui izin akses (Review Permissions).
echo        Fungsi ini otomatis membuat 5 sheet: DB_Anticurang, DB_Mapel, DB_Murid,
echo        Pengaturan, dan Log_Monitoring pada Spreadsheet baru Anda.
echo     4. (Jika belum deploy) Klik Terapkan - Deployment baru - Aplikasi Web:
echo        - Jalankan sebagai     : Saya (Me)
echo        - Yang memiliki akses  : Siapa saja (Anyone)
echo.

set "OPEN_EDITOR="
set /p "OPEN_EDITOR=Buka Editor Apps Script proyek baru di browser sekarang? [Y/T] (default Y): "
if /i "!OPEN_EDITOR!"=="" set "OPEN_EDITOR=Y"
if /i "!OPEN_EDITOR!"=="Y" (
    start "" "https://script.google.com/home/projects/!NEW_SCRIPT_ID!/edit"
)

echo.
echo Proses selesai. Terima kasih!
pause
exit /b 0
