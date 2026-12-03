<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\DocumentStorage;
use App\Services\FirebasePushService;
use App\Services\JwtTokenService;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Mockery\MockInterface;
use RuntimeException;
use Tests\TestCase;

class ApiWorkflowTest extends TestCase
{
    use RefreshDatabase;

    private array $uploadedFiles = [];

    protected function tearDown(): void
    {
        foreach ($this->uploadedFiles as $uploadedFile) {
            Storage::disk($uploadedFile['disk'] ?: 'legacy_documents')->delete($uploadedFile['path']);
        }

        parent::tearDown();
    }

    public function test_health_check_is_public_and_returns_service_status(): void
    {
        $this->getJson('/api/v1/health')
            ->assertOk()
            ->assertJsonPath('status', 'ok')
            ->assertJsonPath('database', 'ok');
    }

    public function test_production_database_seeding_is_blocked(): void
    {
        $this->app->detectEnvironment(fn () => 'production');

        $this->expectException(RuntimeException::class);
        app(DatabaseSeeder::class)->run();
    }

    public function test_initial_admin_command_uses_secret_env_and_only_runs_once(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        putenv('TPE_TEST_ADMIN_PASSWORD=StrongAdmin!123');

        $this->artisan('admin:create-initial', [
            'name' => 'Initial Administrator',
            'email' => 'initial-admin@example.test',
            '--password-env' => 'TPE_TEST_ADMIN_PASSWORD',
        ])->assertExitCode(0);

        $admin = User::query()->where('email', 'initial-admin@example.test')->firstOrFail();
        $this->assertSame('admin', $admin->role);
        $this->assertTrue(Hash::check('StrongAdmin!123', $admin->password));
        $this->artisan('admin:create-initial', [
            'name' => 'Another Administrator',
            'email' => 'another-admin@example.test',
            '--password-env' => 'TPE_TEST_ADMIN_PASSWORD',
        ])->assertExitCode(1);

        putenv('TPE_TEST_ADMIN_PASSWORD');
    }

    public function test_password_reset_reports_missing_production_mail_configuration(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        config(['mail.default' => 'log', 'mail.from.address' => 'support@example.test']);

        $this->postJson('/api/v1/auth/password/forgot', ['email' => 'person@example.test'])
            ->assertStatus(503)
            ->assertJsonPath('message', 'Password reset email delivery is not configured.');
    }

    public function test_authenticated_users_can_register_and_remove_only_their_fcm_token(): void
    {
        $student = User::query()->create([
            'name' => 'Student Example', 'email' => 'student@example.test', 'role' => 'student', 'password' => 'Password123!',
        ]);
        $otherStudent = User::query()->create([
            'name' => 'Other Student', 'email' => 'other@example.test', 'role' => 'student', 'password' => 'Password123!',
        ]);
        $token = app(JwtTokenService::class)->issue($student->id);
        $otherToken = app(JwtTokenService::class)->issue($otherStudent->id);
        $fcmToken = 'test-device-token';

        $this->withToken($token)->postJson('/api/v1/devices/fcm-token', [
            'token' => $fcmToken,
            'platform' => 'android',
        ])->assertOk();
        $this->assertDatabaseHas('device_tokens', [
            'user_id' => $student->id,
            'token_hash' => hash('sha256', $fcmToken),
            'platform' => 'android',
        ]);

        $this->withToken($otherToken)->deleteJson('/api/v1/devices/fcm-token', ['token' => $fcmToken])->assertOk();
        $this->assertDatabaseCount('device_tokens', 1);
        $this->withToken($token)->deleteJson('/api/v1/devices/fcm-token', ['token' => $fcmToken])->assertOk();
        $this->assertDatabaseCount('device_tokens', 0);
    }

    public function test_firebase_push_service_is_safe_when_admin_credentials_are_missing(): void
    {
        $student = User::query()->create([
            'name' => 'Student Example', 'email' => 'student@example.test', 'role' => 'student', 'password' => 'Password123!',
        ]);
        $now = now();
        DB::table('device_tokens')->insert([
            'user_id' => $student->id,
            'token' => 'test-device-token',
            'token_hash' => hash('sha256', 'test-device-token'),
            'platform' => 'android',
            'created_at' => $now,
            'updated_at' => $now,
        ]);
        config(['services.firebase.credentials' => null]);
        app(FirebasePushService::class)->sendToUsers([$student->id], 'Test', 'Test message');

        $this->assertDatabaseCount('device_tokens', 1);
    }

    public function test_document_storage_uses_the_configured_s3_compatible_disk(): void
    {
        Storage::fake('s3');
        config(['filesystems.documents_disk' => 's3']);
        $storage = app(DocumentStorage::class);

        $storedFile = $storage->store(
            UploadedFile::fake()->create('transcript.pdf', 12, 'application/pdf'),
            'test-document.pdf',
        );

        $this->assertSame('s3', $storedFile['disk']);
        Storage::disk('s3')->assertExists($storedFile['path']);
        $this->assertTrue($storage->exists($storedFile['disk'], $storedFile['path']));
        $storage->delete($storedFile['disk'], $storedFile['path']);
        Storage::disk('s3')->assertMissing($storedFile['path']);
    }

    public function test_opening_a_period_creates_in_app_and_push_notifications(): void
    {
        $admin = User::query()->create([
            'name' => 'Admin Example', 'email' => 'admin@example.test', 'role' => 'admin', 'password' => 'Password123!',
        ]);
        $student = User::query()->create([
            'name' => 'Student Example', 'email' => 'student@example.test', 'role' => 'student', 'password' => 'Password123!',
        ]);
        $departmentId = DB::table('departments')->insertGetId([
            'name' => 'Computer Science', 'code' => 'CS', 'created_at' => now(), 'updated_at' => now(),
        ]);
        $semesterId = DB::table('academic_semesters')->insertGetId([
            'academic_year' => '2026/2027', 'semester' => 'Semester I',
            'start_date' => now()->toDateString(), 'end_date' => now()->addMonth()->toDateString(),
            'status' => 'draft', 'is_active' => false, 'created_at' => now(), 'updated_at' => now(),
        ]);
        $courseId = DB::table('courses')->insertGetId([
            'department_id' => $departmentId, 'code' => 'CS101', 'name' => 'Programming', 'credit_hours' => 3,
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $instructor = User::query()->create([
            'name' => 'Instructor Example', 'email' => 'instructor@example.test', 'role' => 'instructor',
            'department_id' => $departmentId, 'password' => 'Password123!',
        ]);
        $assignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $instructor->id, 'course_id' => $courseId, 'academic_semester_id' => $semesterId,
            'section' => 'A', 'created_at' => now(), 'updated_at' => now(),
        ]);
        DB::table('student_enrollments')->insert([
            'student_id' => $student->id, 'course_assignment_id' => $assignmentId,
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $this->mock(FirebasePushService::class, function (MockInterface $mock) use ($student, $semesterId) {
            $mock->shouldReceive('sendToUsers')->once()->with(
                [$student->id],
                'Evaluation period opened',
                'Evaluations are open for 2026/2027 Semester I.',
                ['type' => 'evaluation', 'period_id' => (string) $semesterId],
            );
        });

        $this->withToken(app(JwtTokenService::class)->issue($admin->id))
            ->postJson('/api/v1/admin/periods/'.$semesterId.'/open')
            ->assertOk();
        $this->assertDatabaseHas('notifications', [
            'user_id' => $student->id,
            'title' => 'Evaluation period opened',
            'type' => 'evaluation',
        ]);
    }

    public function test_login_issues_a_jwt_accepted_by_the_me_endpoint(): void
    {
        $student = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'password' => 'Password123!',
            'role' => 'student',
        ]);

        $login = $this->postJson('/api/v1/auth/login', [
            'email' => $student->email,
            'password' => 'Password123!',
        ])->assertOk()->assertJsonPath('data.user.role', 'student');

        $this->withToken($login->json('data.token'))
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.id', $student->id);
    }

    public function test_logout_revokes_only_the_current_jwt(): void
    {
        $student = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'password' => 'Password123!',
            'role' => 'student',
        ]);
        $tokens = app(JwtTokenService::class);
        $token = $tokens->issue($student->id);
        $otherToken = $tokens->issue($student->id);

        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertOk();
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
        $this->withToken($otherToken)->getJson('/api/v1/auth/me')->assertOk();
    }

    public function test_authenticated_users_can_read_notifications(): void
    {
        $user = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        $otherUser = User::query()->create([
            'name' => 'Other Student',
            'email' => 'other@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        $notificationId = DB::table('notifications')->insertGetId([
            'user_id' => $user->id,
            'title' => 'Evaluation period opened',
            'body' => 'You can submit your feedback.',
            'type' => 'info',
            'is_read' => false,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $otherNotificationId = DB::table('notifications')->insertGetId([
            'user_id' => $otherUser->id,
            'title' => 'Private notice',
            'body' => 'This belongs to another account.',
            'type' => 'info',
            'is_read' => false,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $token = app(JwtTokenService::class)->issue($user->id);
        $this->withToken($token)
            ->getJson('/api/v1/notifications?locale=en')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $notificationId)
            ->assertJsonPath('data.0.is_read', false);

        $this->withToken($token)->postJson('/api/v1/notifications/'.$notificationId.'/read')
            ->assertOk();
        $this->assertDatabaseHas('notifications', ['id' => $notificationId, 'is_read' => true]);

        $this->withToken($token)->postJson('/api/v1/notifications/'.$otherNotificationId.'/read')
            ->assertNotFound();
    }

    public function test_users_can_change_their_password_with_their_current_password(): void
    {
        $user = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);

        $this->withToken(app(JwtTokenService::class)->issue($user->id))
            ->putJson('/api/v1/auth/password', [
                'current_password' => 'Password123!',
                'password' => 'Changed123!',
                'password_confirmation' => 'Changed123!',
            ])
            ->assertOk();

        $this->assertTrue(Hash::check('Changed123!', $user->fresh()->password));
        $this->withToken(app(JwtTokenService::class)->issue($user->id))
            ->putJson('/api/v1/auth/password', [
                'current_password' => 'WrongPassword!',
                'password' => 'Another123!',
                'password_confirmation' => 'Another123!',
            ])
            ->assertUnprocessable();
    }

    public function test_opening_and_publishing_a_period_notifies_only_relevant_users(): void
    {
        $departmentId = DB::table('departments')->insertGetId(['name' => 'Computer Science', 'code' => 'CS']);
        $admin = User::query()->create([
            'name' => 'Admin Example',
            'email' => 'admin@example.test',
            'role' => 'admin',
            'password' => 'Password123!',
        ]);
        $student = User::query()->create([
            'name' => 'Enrolled Student',
            'email' => 'student@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        $otherStudent = User::query()->create([
            'name' => 'Unenrolled Student',
            'email' => 'other@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        $instructor = User::query()->create([
            'name' => 'Instructor Example',
            'email' => 'instructor@example.test',
            'role' => 'instructor',
            'department_id' => $departmentId,
            'password' => 'Password123!',
        ]);
        $semesterId = DB::table('academic_semesters')->insertGetId([
            'academic_year' => '2026/2027',
            'semester' => 'Semester I',
            'start_date' => now()->toDateString(),
            'end_date' => now()->addMonth()->toDateString(),
            'status' => 'draft',
            'is_active' => false,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $courseId = DB::table('courses')->insertGetId([
            'department_id' => $departmentId,
            'code' => 'CS101',
            'name' => 'Programming',
            'credit_hours' => 3,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $assignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $instructor->id,
            'course_id' => $courseId,
            'academic_semester_id' => $semesterId,
            'section' => 'A',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        DB::table('student_enrollments')->insert([
            'student_id' => $student->id,
            'course_assignment_id' => $assignmentId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $token = app(JwtTokenService::class)->issue($admin->id);

        $this->withToken($token)->postJson('/api/v1/admin/periods/'.$semesterId.'/open')->assertOk();
        $this->assertDatabaseHas('notifications', [
            'user_id' => $student->id,
            'title' => 'Evaluation period opened',
        ]);
        $this->assertDatabaseMissing('notifications', ['user_id' => $otherStudent->id]);

        $this->withToken($token)->postJson('/api/v1/admin/periods/'.$semesterId.'/publish')->assertOk();
        $this->assertDatabaseHas('notifications', [
            'user_id' => $instructor->id,
            'title' => 'Evaluation results published',
        ]);
    }

    public function test_password_reset_request_issues_a_token_that_can_be_used_once(): void
    {
        $user = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        Notification::fake();

        $this->postJson('/api/v1/auth/password/forgot', ['email' => $user->email])
            ->assertOk();

        $token = null;
        $resetNotification = null;
        Notification::assertSentTo($user, ResetPassword::class, function ($notification) use (&$token, &$resetNotification) {
            $token = $notification->token;
            $resetNotification = $notification;

            return true;
        });
        $mail = $resetNotification->toMail($user);
        $this->assertStringContainsString('/reset-password?token=', $mail->actionUrl);
        $this->assertStringContainsString('email=student%40example.test', $mail->actionUrl);
        $payload = [
            'email' => $user->email,
            'token' => $token,
            'password' => 'Updated123!',
            'password_confirmation' => 'Updated123!',
        ];

        $this->postJson('/api/v1/auth/password/reset', $payload)->assertOk();
        $this->assertTrue(Hash::check('Updated123!', $user->fresh()->password));
        $this->postJson('/api/v1/auth/password/reset', $payload)->assertUnprocessable();

        Notification::fake();
        $this->postJson('/api/v1/auth/password/forgot', ['email' => 'missing@example.test'])
            ->assertOk();
        Notification::assertNothingSent();
    }

    public function test_admin_rating_and_report_export_endpoints_are_available(): void
    {
        $admin = User::query()->create([
            'name' => 'Admin Example',
            'email' => 'admin@example.test',
            'role' => 'admin',
            'password' => 'Password123!',
        ]);
        $token = app(JwtTokenService::class)->issue($admin->id);

        $this->withToken($token)->getJson('/api/v1/admin/evaluation-ratings')
            ->assertOk()
            ->assertJsonPath('data', [])
            ->assertJsonPath('meta.total', 0);

        $response = $this->withToken($token)->get('/api/v1/reports/export?type=teacher&format=csv');
        $response->assertOk()->assertHeader('content-type', 'text/csv; charset=UTF-8');
        $this->assertStringContainsString('scope_name,academic_year,semester,category,criterion,average_score,responses', $response->getContent());

        $student = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'role' => 'student',
            'password' => 'Password123!',
        ]);
        $studentToken = app(JwtTokenService::class)->issue($student->id);
        $this->withToken($studentToken)->getJson('/api/v1/admin/evaluation-ratings')->assertForbidden();
        $this->withToken($studentToken)->get('/api/v1/reports/export?type=teacher&format=csv')->assertForbidden();
    }

    public function test_admin_ratings_and_exports_respect_the_response_threshold(): void
    {
        $departmentId = DB::table('departments')->insertGetId(['name' => 'Computer Science', 'code' => 'CS']);
        $admin = User::query()->create([
            'name' => 'Admin Example',
            'email' => 'admin@example.test',
            'role' => 'admin',
            'password' => 'Password123!',
        ]);
        $instructor = User::query()->create([
            'name' => 'Instructor Example',
            'email' => 'instructor@example.test',
            'role' => 'instructor',
            'department_id' => $departmentId,
            'password' => 'Password123!',
        ]);
        $smallGroupInstructor = User::query()->create([
            'name' => 'Small Group Instructor',
            'email' => 'small@example.test',
            'role' => 'instructor',
            'department_id' => $departmentId,
            'password' => 'Password123!',
        ]);
        $semesterId = DB::table('academic_semesters')->insertGetId([
            'academic_year' => '2026/2027',
            'semester' => 'Semester I',
            'start_date' => now()->toDateString(),
            'end_date' => now()->addMonth()->toDateString(),
            'min_response_threshold' => 2,
            'status' => 'closed',
            'is_active' => false,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $courseId = DB::table('courses')->insertGetId([
            'department_id' => $departmentId,
            'code' => 'CS101',
            'name' => 'Programming',
            'credit_hours' => 3,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $qualifyingAssignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $instructor->id,
            'course_id' => $courseId,
            'academic_semester_id' => $semesterId,
            'section' => 'A',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $smallGroupAssignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $smallGroupInstructor->id,
            'course_id' => $courseId,
            'academic_semester_id' => $semesterId,
            'section' => 'B',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $categoryId = DB::table('criteria_categories')->insertGetId([
            'name' => 'Teaching', 'created_at' => now(), 'updated_at' => now(),
        ]);
        $criterionId = DB::table('criteria')->insertGetId([
            'category_id' => $categoryId,
            'question' => 'Explains concepts clearly.',
            'min_rating' => 1,
            'max_rating' => 5,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        foreach ([[$qualifyingAssignmentId, 'safe response one'], [$qualifyingAssignmentId, 'safe response two'], [$smallGroupAssignmentId, 'private small group']] as [$assignmentId, $comment]) {
            $evaluationId = DB::table('evaluations')->insertGetId([
                'course_assignment_id' => $assignmentId,
                'comment' => $comment,
                'submitted_at' => now(),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            DB::table('evaluation_ratings')->insert([
                'evaluation_id' => $evaluationId,
                'criterion_id' => $criterionId,
                'score' => $assignmentId === $qualifyingAssignmentId ? 4 : 1,
                'comment' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }

        $token = app(JwtTokenService::class)->issue($admin->id);
        $ratings = $this->withToken($token)->getJson('/api/v1/admin/evaluation-ratings')
            ->assertOk()
            ->assertJsonPath('meta.total', 2)
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.ratings.0.criterion', 'Explains concepts clearly.')
            ->assertJsonMissingPath('data.0.submitted_at');
        $this->assertStringNotContainsString('private small group', $ratings->getContent());
        $this->assertStringNotContainsString('Small Group Instructor', $ratings->getContent());

        $csv = $this->withToken($token)->get('/api/v1/reports/export?type=teacher&format=csv');
        $csv->assertOk()->assertHeader('content-type', 'text/csv; charset=UTF-8');
        $this->assertStringContainsString('Instructor Example', $csv->getContent());
        $this->assertStringNotContainsString('Small Group Instructor', $csv->getContent());

        foreach (['course', 'department', 'college'] as $type) {
            $export = $this->withToken($token)->get('/api/v1/reports/export?type='.$type.'&format=csv');
            $export->assertOk()->assertHeader('content-type', 'text/csv; charset=UTF-8');
            if ($type === 'college') {
                $this->assertStringContainsString('Institution-wide', $export->getContent());
            }
        }

        $pdf = $this->withToken($token)->get('/api/v1/reports/export?type=participation&format=pdf');
        $pdf->assertOk()->assertHeader('content-type', 'application/pdf');
        $this->assertStringStartsWith('%PDF-1.4', $pdf->getContent());
    }

    public function test_evaluation_is_anonymous_and_duplicate_submissions_are_blocked(): void
    {
        $departmentId = DB::table('departments')->insertGetId(['name' => 'Computer Science', 'code' => 'CS']);
        $student = User::query()->create([
            'name' => 'Student Example',
            'email' => 'student@example.test',
            'role' => 'student',
            'department_id' => $departmentId,
            'password' => 'Password123!',
        ]);
        $instructor = User::query()->create([
            'name' => 'Instructor Example',
            'email' => 'instructor@example.test',
            'role' => 'instructor',
            'department_id' => $departmentId,
            'password' => 'Password123!',
        ]);
        $semesterId = DB::table('academic_semesters')->insertGetId([
            'academic_year' => '2026/2027',
            'semester' => 'Semester I',
            'start_date' => now()->toDateString(),
            'end_date' => now()->addMonth()->toDateString(),
            'status' => 'open',
            'is_active' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $courseId = DB::table('courses')->insertGetId([
            'department_id' => $departmentId,
            'code' => 'CS101',
            'name' => 'Programming',
            'credit_hours' => 3,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $assignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $instructor->id,
            'course_id' => $courseId,
            'academic_semester_id' => $semesterId,
            'section' => 'A',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $assignmentId = DB::table('course_assignments')->insertGetId([
            'instructor_id' => $instructor->id,
            'course_id' => $courseId,
            'academic_semester_id' => $semesterId,
            'section' => 'B',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        DB::table('student_enrollments')->insert([
            'student_id' => $student->id,
            'course_assignment_id' => $assignmentId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $categoryId = DB::table('criteria_categories')->insertGetId([
            'name' => 'Teaching', 'created_at' => now(), 'updated_at' => now(),
        ]);
        $criterionId = DB::table('criteria')->insertGetId([
            'category_id' => $categoryId,
            'question' => 'Explains concepts clearly.',
            'min_rating' => 1,
            'max_rating' => 5,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $token = app(JwtTokenService::class)->issue($student->id);
        $this->withToken($token)->getJson('/api/v1/evaluations/form')
            ->assertOk()
            ->assertJsonPath('data.period.id', $semesterId)
            ->assertJsonPath('data.teacher_courses.0.course_assignment_id', $assignmentId)
            ->assertJsonPath('data.teacher_courses.0.teachers.0.id', $instructor->id);
        $payload = [
            'teacher_id' => $instructor->id,
            'course_id' => $courseId,
            'course_assignment_id' => $assignmentId,
            'evaluation_period_id' => $semesterId,
            'comments' => 'Helpful teaching.',
            'items' => [['criterion_id' => $criterionId, 'score' => 5]],
        ];

        $this->withToken($token)->postJson('/api/v1/evaluations/submit', $payload)->assertCreated();
        $this->withToken($token)->postJson('/api/v1/evaluations/submit', $payload)->assertStatus(409);

        $this->assertDatabaseCount('evaluations', 1);
        $this->assertDatabaseCount('evaluation_participations', 1);
        $this->assertDatabaseHas('evaluation_participations', ['student_id' => $student->id, 'course_assignment_id' => $assignmentId]);
        $this->assertFalse(in_array('student_id', DB::getSchemaBuilder()->getColumnListing('evaluations'), true));
        $this->assertFalse(in_array('student_id', DB::getSchemaBuilder()->getColumnListing('evaluation_ratings'), true));
    }

    public function test_reports_hide_feedback_from_semesters_below_the_response_threshold(): void
    {
        $departmentId = DB::table('departments')->insertGetId(['name' => 'Computer Science', 'code' => 'CS']);
        $admin = User::query()->create([
            'name' => 'Admin Example', 'email' => 'admin@example.test', 'role' => 'admin', 'password' => 'Password123!',
        ]);
        $instructor = User::query()->create([
            'name' => 'Instructor Example', 'email' => 'instructor@example.test', 'role' => 'instructor',
            'department_id' => $departmentId, 'password' => 'Password123!',
        ]);
        $semesterIds = [];
        foreach (['2025/2026', '2026/2027'] as $year) {
            $semesterIds[] = DB::table('academic_semesters')->insertGetId([
                'academic_year' => $year,
                'semester' => 'Semester I',
                'start_date' => now()->toDateString(),
                'end_date' => now()->addMonth()->toDateString(),
                'min_response_threshold' => 2,
                'status' => 'closed',
                'is_active' => false,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
        $courseId = DB::table('courses')->insertGetId([
            'department_id' => $departmentId,
            'code' => 'CS101',
            'name' => 'Programming',
            'credit_hours' => 3,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $assignmentIds = [];
        foreach ($semesterIds as $semesterId) {
            $assignmentIds[] = DB::table('course_assignments')->insertGetId([
                'instructor_id' => $instructor->id,
                'course_id' => $courseId,
                'academic_semester_id' => $semesterId,
                'section' => 'A',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
        $categoryId = DB::table('criteria_categories')->insertGetId([
            'name' => 'Teaching', 'created_at' => now(), 'updated_at' => now(),
        ]);
        $criterionId = DB::table('criteria')->insertGetId([
            'category_id' => $categoryId,
            'question' => 'Explains concepts clearly.',
            'min_rating' => 1,
            'max_rating' => 5,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        foreach ([
            [$assignmentIds[0], 'Below threshold comment', 1],
            [$assignmentIds[1], 'Qualifying comment one', 3],
            [$assignmentIds[1], 'Qualifying comment two', 5],
        ] as $index => [$assignmentId, $comment, $score]) {
            $evaluationId = DB::table('evaluations')->insertGetId([
                'course_assignment_id' => $assignmentId,
                'comment' => $comment,
                'submitted_at' => now()->addSeconds($index),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            DB::table('evaluation_ratings')->insert([
                'evaluation_id' => $evaluationId,
                'criterion_id' => $criterionId,
                'score' => $score,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }

        $tokens = app(JwtTokenService::class);
        $adminToken = $tokens->issue($admin->id);
        $instructorToken = $tokens->issue($instructor->id);
        $instructorReport = $this->withToken($adminToken)->getJson('/api/v1/reports/instructor/'.$instructor->id)
            ->assertOk()->assertJsonPath('data.total_respondents', 2)
            ->assertJsonPath('data.criteria.0.average_score', 4);
        $this->assertNotContains('Below threshold comment', $instructorReport->json('data.comments'));

        $departmentReport = $this->withToken($adminToken)->getJson('/api/v1/reports/department/'.$departmentId)
            ->assertOk()->assertJsonPath('data.total_respondents', 2)
            ->assertJsonPath('data.criteria.0.average_score', 4);
        $this->assertNotContains('Below threshold comment', $departmentReport->json('data.comments'));

        $this->withToken($instructorToken)->getJson('/api/v1/results/me')
            ->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.period_id', $semesterIds[1])
            ->assertJsonPath('data.0.categories.0.average_score', 4);
    }

    public function test_admin_and_student_can_exchange_files_with_recipient_checks(): void
    {
        $departmentId = DB::table('departments')->insertGetId(['name' => 'Computer Science', 'code' => 'CS']);
        $admin = User::query()->create([
            'name' => 'Admin Example', 'email' => 'admin@example.test', 'role' => 'admin', 'password' => 'Password123!',
        ]);
        $student = User::query()->create([
            'name' => 'Student Example', 'email' => 'student@example.test', 'role' => 'student',
            'department_id' => $departmentId, 'password' => 'Password123!',
        ]);
        $otherStudent = User::query()->create([
            'name' => 'Other Student', 'email' => 'other@example.test', 'role' => 'student',
            'department_id' => $departmentId, 'password' => 'Password123!',
        ]);
        $tokens = app(JwtTokenService::class);
        $adminToken = $tokens->issue($admin->id);
        $studentToken = $tokens->issue($student->id);

        $adminUpload = $this->post('/api/v1/files/upload', [
            'file' => UploadedFile::fake()->createWithContent('admin-note.pdf', "%PDF-1.4\nAdmin file\n"),
            'title' => 'Student notice',
            'recipient_type' => 'student',
            'recipient_id' => $student->id,
        ], ['Authorization' => 'Bearer '.$adminToken, 'Accept' => 'application/json'])
            ->assertCreated()->assertJsonPath('data.recipient_type', 'student');
        $adminFileId = $adminUpload->json('data.id');
        $this->recordUploadedPath($adminFileId);
        $storedFile = DB::table('shared_files')->find($adminFileId);
        $this->assertSame('local', $storedFile->storage_disk);
        $this->assertTrue(Storage::disk($storedFile->storage_disk)->exists($storedFile->stored_path));

        $this->withToken($studentToken)->getJson('/api/v1/files/inbox')
            ->assertOk()->assertJsonPath('data.0.title', 'Student notice');
        $this->withToken(app(JwtTokenService::class)->issue($otherStudent->id))
            ->get('/api/v1/files/'.$adminFileId.'/download')
            ->assertForbidden();
        $this->withToken($studentToken)->get('/api/v1/files/'.$adminFileId.'/download')
            ->assertOk()->assertHeader('Content-Type', 'application/pdf');

        $studentUpload = $this->post('/api/v1/files/upload', [
            'file' => UploadedFile::fake()->createWithContent('student-work.pdf', "%PDF-1.4\nStudent file\n"),
            'title' => 'Coursework',
        ], ['Authorization' => 'Bearer '.$studentToken, 'Accept' => 'application/json'])
            ->assertCreated()->assertJsonPath('data.recipient_type', 'admin');
        $this->recordUploadedPath($studentUpload->json('data.id'));

        $this->withToken($adminToken)->getJson('/api/v1/files/inbox')
            ->assertOk()->assertJsonFragment(['title' => 'Coursework']);
        $this->withToken($studentToken)->getJson('/api/v1/files/sent')
            ->assertOk()->assertJsonFragment(['title' => 'Coursework']);
    }

    private function recordUploadedPath(int $id): void
    {
        $file = DB::table('shared_files')->where('id', $id)->first(['stored_path', 'storage_disk']);
        if ($file !== null) {
            $this->uploadedFiles[] = ['path' => $file->stored_path, 'disk' => $file->storage_disk];
        }
    }
}
