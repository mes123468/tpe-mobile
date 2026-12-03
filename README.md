# Wachemo University Durame Campus TPE

This workspace contains the Flutter mobile application and a Laravel 12 REST API in `backend/`. The API uses MySQL for durable application data, signed bearer JWTs for stateless authentication, and a configurable private filesystem disk for shared files.

## Requirements

- PHP 8.2 or newer with `pdo_mysql`, `fileinfo`, `mbstring`, `openssl`, `sodium`, and `zip` extensions
- Composer 2
- MySQL 8 (or a compatible MySQL service)
- Flutter 3.10+ and Dart 3

## Run locally on Windows

Open PowerShell in `backend/` and install the PHP dependencies:

```powershell
Set-Location backend
composer install
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

If Composer reports missing `ext-sodium`, make sure your PHP installation includes it and enable `extension=sodium` in the active `php.ini` (check the active file with `php --ini`), then rerun `composer install`.

Create the database in MySQL (enter the local MySQL root password when prompted):

```powershell
mysql -u root -p -e "CREATE DATABASE wcu_tpe CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
```

Edit `backend/.env` and set `DB_HOST`, `DB_PORT`, `DB_DATABASE=wcu_tpe`, `DB_USERNAME`, and `DB_PASSWORD` for that database. Set `JWT_SECRET` to a private random value (for example, generate one with `php -r "echo bin2hex(random_bytes(32)), PHP_EOL;"`). `DATABASE_URL` can be used instead of the individual database fields. Then prepare the application and seed test data:

```powershell
php artisan key:generate
php artisan migrate --seed
```

Start the API bound to every local network interface on port 3000:

```powershell
$env:PORT = '3000'
php artisan serve --host=0.0.0.0 --port=$env:PORT
```

To keep the local API and MySQL available after closing the terminal and start them again when this Windows account signs in, run this once from PowerShell in `backend/`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-local-api-task.ps1
```

This registers a per-user Task Scheduler task and starts its supervisor immediately. It restarts MySQL or the API if either listener stops. It runs only while this account is signed in; running as a Windows service before sign-in requires administrator access. The supervisor uses `C:\php\php.exe` and `C:\mysql\mysql-8.0.46-winx64\bin\mysqld.exe`, matching the local installation. To remove automatic startup, run `Unregister-ScheduledTask -TaskName 'WCU TPE Local API' -Confirm:$false` in PowerShell.

The health check is `http://127.0.0.1:3000/api/v1/health`. On the Android emulator use `http://10.0.2.2:3000/api/v1`; the Flutter debug build selects this host automatically. For a physical phone, connect it to the same Wi-Fi/hotspot, allow inbound TCP port 3000 in Windows Firewall if prompted, and set the mobile app's API URL to `http://<PC-IP>:3000/api/v1` (find the PC address with `ipconfig`). The server binds to `0.0.0.0`; keep the firewall rule limited to trusted private networks.

If uploads larger than 2 MB are rejected by PHP, enable the provided `backend/php.ini` limits or set `upload_max_filesize=21M` and `post_max_size=22M` in the active PHP configuration, then restart the server.

## Seed accounts

All seeded users have the password `Password123!`:

| Role | Email |
| --- | --- |
| Admin | `admin@wcu.edu.et` |
| Department head | `head@wcu.edu.et` |
| Instructor | `instructor@wcu.edu.et` |
| Student | `student@wcu.edu.et` |
| Student | `student2@wcu.edu.et` |
| Student | `business.student@wcu.edu.et` |

Seed accounts are for local testing only. Production seeding is blocked by both seeders. Public registration creates student accounts only; create additional privileged roles through the admin user-management API. Never expose or reuse the sample password outside local testing.

### Create the first production administrator

After the production migrations finish, temporarily add a strong `ADMIN_BOOTSTRAP_PASSWORD` secret to the Render service environment, then run this once from the service shell:

```sh
php artisan admin:create-initial "Campus Administrator" admin@your-domain.example
```

The command is production-only, reads the password from the environment, validates its strength, and refuses to run if an administrator already exists. Remove `ADMIN_BOOTSTRAP_PASSWORD` from Render after the command succeeds. Do not use `php artisan migrate --seed` or `db:seed` in production.

## Main API routes

All API routes start with `/api/v1` and CORS allows all origins as requested.

- `GET /health`
- `POST /auth/register`, `POST /auth/login`, `GET /auth/me`
- `GET /criteria`, `POST /criteria`
- `GET /student/pending-evaluations`, `POST /evaluations/submit`
- `GET /reports/instructor/{id}`, `GET /reports/department/{id}`
- `POST /files/upload`, `GET /files/inbox`, `GET /files/sent`
- `GET /files/{id}/download`, `DELETE /files/{id}`
- Admin management routes under `/admin`, including users, departments, courses, assignments, enrollments, criteria, and semesters

Send the access token on protected routes as `Authorization: Bearer <token>`. Students' file uploads always enter the admin inbox. Admin uploads can target one student, one department, or all students. Allowed files are PDF, DOC/DOCX, XLS/XLSX, JPG, PNG, and ZIP (maximum 20 MB). Evaluation responses and student submission status are stored in separate tables; rating/comment records contain no student ID.

## Deploy

The root `render.yaml` defines a Docker web service for the Laravel API on Render's Free plan. To use it, push the repository to GitHub, create a Blueprint in the Render Dashboard from that repository, and deploy the Blueprint. The container runs `php artisan migrate --force --no-interaction` at startup because free web services do not support pre-deploy commands.

Render does not provide a free, permanent MySQL database. Before deploying, provision a MySQL database with a provider that allows secure connections from Render, then enter its host, database name, username, and password when Render requests the Blueprint's `DB_*` values; the database provider may charge separately. If the provider requires a TLS CA certificate, upload it to Render as a secret file and set `MYSQL_ATTR_SSL_CA` to its `/etc/secrets/` path; the Laravel MySQL connection is configured to use this variable. Generate an application key from the `backend/` directory with `php artisan key:generate --show` and enter the result as `APP_KEY`; Render generates `JWT_SECRET` automatically. Keep database credentials and the application key in Render's environment settings, never in Git. `APP_URL` is sourced from the Render service's public URL. Migrations run each time the service starts; do not run `php artisan migrate --seed` in production because the sample seeder creates accounts with a publicly documented test password.

Free Render web services can sleep after 15 minutes without traffic, may restart at any time, and share a 750-hour monthly allowance across the workspace. They have no persistent disk, so uploaded documents stored on the service filesystem can disappear after a restart or deploy. For durable uploads, use an external object-storage service; this may have a separate cost. Free services also cannot send mail through SMTP ports 25, 465, or 587, so use an email API provider if password-reset emails are required.

Configure durable document storage with an S3-compatible bucket (including Cloudflare R2). The Render Blueprint sets `DOCUMENTS_DISK=s3` and requests `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_DEFAULT_REGION`, and `AWS_BUCKET`; it also exposes optional `AWS_ENDPOINT` and `AWS_USE_PATH_STYLE_ENDPOINT` settings. For R2, set `AWS_ENDPOINT` to the account endpoint and `AWS_USE_PATH_STYLE_ENDPOINT=true`. The local `backend/.env.example` deliberately keeps `DOCUMENTS_DISK=local`; set the S3 variables there only when configuring local S3 testing. The database stores each file's storage disk, object key, original name, MIME type, and size. Existing local records continue to use the legacy local disk until they are migrated/copied.

For password resets on Render, configure `MAIL_MAILER=resend`, a verified sender in `MAIL_FROM_ADDRESS`, and `RESEND_KEY` in Render's secret environment settings. These settings are named in both `render.yaml` and `backend/.env.example`; local development retains `MAIL_MAILER=log`. The API returns HTTP 503 with a configuration/delivery message when the provider is unavailable instead of silently logging reset email. To enable push delivery, upload the Firebase Admin service-account JSON from the **same Firebase project** as the Android client config to Render as a secret file and set `FIREBASE_CREDENTIALS` to its mounted path (for example `/etc/secrets/firebase-admin.json`). Never commit the service-account JSON. The Flutter app registers FCM registration tokens after sign-in; Laravel sends evaluation-period-open and results-published notifications through the Firebase Admin SDK. This deliberately does not enable the newer FID registration mode because the current PHP Admin SDK targets registration tokens; Firebase marks the old client methods deprecated, so migrate both client and server together before that compatibility path is removed. Without the Admin secret file, in-app notifications still work but push is disabled and the server logs the missing configuration.

After the deploy succeeds, verify `https://<your-render-service>.onrender.com/api/v1/health` returns JSON with `status: ok`; the API base URL for clients is the same address ending in `/api/v1`. The Blueprint makes the Render web service free to deploy, but it does not make the external database, durable file storage, email service, or other providers free.

### Verify the live API and student authentication

From the repository root, run the reusable PowerShell check after the API and database are live. Supply a unique test email; the script prompts for the password as a secure input, creates a student account, logs in, checks `/auth/me`, logs out, and confirms the same token is rejected. The test account remains in the database, so use a dedicated test address and do not use a real user's credentials.

```powershell
.\scripts\verify-production.ps1 -StudentName 'Production Smoke Test' -StudentEmail 'your-unique-test-address@example.com'
```

## Flutter app

Run the app from the repository root with `flutter pub get` followed by `flutter run`. Debug uses port 3000 by default; on a physical phone, update the API URL in the app's server settings to the PC's LAN IP. Release builds use the configured HTTPS API URL and never fall back to emulator or localhost addresses.

### Build and install an Android APK

1. Install Flutter and the Android SDK, then connect to the backend as described above. For Firebase-enabled builds, put the Firebase-generated Android config for `edu.wachemu.tpe` at `android/app/google-services.json`.
2. From the repository root, build a debug APK:

   ```powershell
   flutter pub get
   flutter build apk --debug
   ```

3. The APK is created at `build\app\outputs\flutter-apk\app-debug.apk`. Copy it to the Android phone using USB, cloud storage, or another trusted file-transfer method.
4. On the phone, open the APK with Files/Downloads. If prompted, allow that app to install unknown apps, return to the APK, and tap **Install**.

With Android Platform Tools installed and USB debugging enabled, you can install directly from PowerShell instead:

```powershell
adb install -r .\build\app\outputs\flutter-apk\app-debug.apk
```

The debug APK is intended for testing and local sharing, not public release. To create a release signing keystore outside the repository, run this from PowerShell (keytool prompts for passwords and certificate details):

```powershell
New-Item -ItemType Directory -Force -Path (Join-Path $env:USERPROFILE 'keys')
keytool -genkeypair -v -keystore (Join-Path $env:USERPROFILE 'keys\tpe-upload-key.jks') -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias tpe-upload
```

Create the ignored `android\key.properties` file with your private values (the command opens Notepad and prompts to create the file if it is missing). Use forward slashes in `storeFile` so Java properties parsing handles the Windows path correctly:

```powershell
notepad .\android\key.properties
```

Enter this template, replacing all placeholders with your own values:

```properties
storeFile=C:/Users/<YOUR_WINDOWS_USERNAME>/keys/tpe-upload-key.jks
storePassword=<YOUR_PRIVATE_STORE_PASSWORD>
keyAlias=tpe-upload
keyPassword=<YOUR_PRIVATE_KEY_PASSWORD>
```

Replace every placeholder with your own values; do not add this file or the keystore to Git. Keep a secure backup of the keystore and passwords, because losing them prevents signing compatible app updates.

Build the production APK with the API URL baked in:

```powershell
flutter build apk --release --dart-define=TPE_API_BASE_URL=https://wcu-durame-tpe-api.onrender.com/api/v1
```

The APK is at `build\app\outputs\flutter-apk\app-release.apk`. The current configured Render URL must first return HTTP 200 from `/api/v1/health`; an earlier check returned Render's `404 no-server`, which means the service still needs a successful deployment.

Verify the release signature with Android SDK Build Tools, then compare its certificate fingerprint with the keystore certificate:

```powershell
$apk = '.\build\app\outputs\flutter-apk\app-release.apk'
$buildTools = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Android\Sdk\build-tools') -Directory | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
$apksigner = Join-Path $buildTools.FullName 'apksigner.bat'
& $apksigner verify --verbose --print-certs $apk
if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
keytool -list -v -keystore (Join-Path $env:USERPROFILE 'keys\tpe-upload-key.jks') -alias tpe-upload
```

Confirm `apksigner` reports `Verifies` and compare the SHA-256 certificate digest with the keystore's certificate before distributing the APK.

### End-to-end release verification

Run the same checklist on an Android emulator and the TECNO Android 11 device:

1. Open `https://wcu-durame-tpe-api.onrender.com/api/v1/health`; verify HTTP 200 and JSON with `status: ok` and `database: ok`.
2. Register a student, log in, confirm the authenticated session survives an app restart, and verify logout invalidates that session.
3. Submit an evaluation online, submit one while offline, reconnect, and confirm sync completes without duplicate submissions.
4. Verify student/instructor reports and anonymity thresholds; as the initial administrator, perform a real admin action such as opening a period and confirm in-app plus push notifications (when Firebase Admin is configured).
5. Upload and download a file using the configured object store, request a password reset and receive the real provider email, then complete the reset with its token.

The Firebase Android client config for package `edu.wachemu.tpe` belongs at `android/app/google-services.json`; it is separate from the private Firebase Admin service-account file used by Laravel.