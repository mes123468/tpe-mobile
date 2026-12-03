<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use RuntimeException;

class SampleDataSeeder extends Seeder
{
    public function run(): void
    {
        if (app()->environment('production')) {
            throw new RuntimeException('Sample data seeding is disabled in production.');
        }
        $departmentData = [
            ['name' => 'Computer Science', 'code' => 'CS'],
            ['name' => 'Business Administration', 'code' => 'BA'],
            ['name' => 'Accounting and Finance', 'code' => 'AF'],
        ];
        foreach ($departmentData as $department) {
            DB::table('departments')->updateOrInsert(['code' => $department['code']], $department + ['updated_at' => now(), 'created_at' => now()]);
        }
        $departments = DB::table('departments')->pluck('id', 'code');

        $people = [
            ['name' => 'Campus Administrator', 'email' => 'admin@wcu.edu.et', 'role' => 'admin', 'department_id' => null, 'employee_or_student_id' => 'WCU-ADMIN-001'],
            ['name' => 'Dr. Alemu Bekele', 'email' => 'instructor@wcu.edu.et', 'role' => 'instructor', 'department_id' => $departments['CS'], 'employee_or_student_id' => 'WCU-INS-001'],
            ['name' => 'Dr. Hana Tesfaye', 'email' => 'head@wcu.edu.et', 'role' => 'department_head', 'department_id' => $departments['CS'], 'employee_or_student_id' => 'WCU-DH-001'],
            ['name' => 'Mimi Tadesse', 'email' => 'student@wcu.edu.et', 'role' => 'student', 'department_id' => $departments['CS'], 'employee_or_student_id' => 'WCU-ST-001'],
            ['name' => 'Dawit Girma', 'email' => 'student2@wcu.edu.et', 'role' => 'student', 'department_id' => $departments['CS'], 'employee_or_student_id' => 'WCU-ST-002'],
            ['name' => 'Selamawit Kassa', 'email' => 'business.student@wcu.edu.et', 'role' => 'student', 'department_id' => $departments['BA'], 'employee_or_student_id' => 'WCU-ST-003'],
        ];
        foreach ($people as $person) {
            DB::table('users')->updateOrInsert(['email' => $person['email']], $person + [
                'phone' => null,
                'client_uuid' => null,
                'is_active' => true,
                'is_local_demo' => false,
                'password' => Hash::make('Password123!'),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
        $users = DB::table('users')->pluck('id', 'email');

        $semester = [
            'academic_year' => '2026/2027',
            'semester' => 'Semester I',
            'start_date' => now()->subDays(30)->toDateString(),
            'end_date' => now()->addMonths(5)->toDateString(),
            'min_response_threshold' => 1,
            'status' => 'open',
            'is_active' => true,
            'updated_at' => now(),
            'created_at' => now(),
        ];
        DB::table('academic_semesters')->where('is_active', true)->update(['is_active' => false, 'updated_at' => now()]);
        DB::table('academic_semesters')->updateOrInsert(
            ['academic_year' => $semester['academic_year'], 'semester' => $semester['semester']],
            $semester,
        );
        $semesterId = DB::table('academic_semesters')->where('academic_year', '2026/2027')->where('semester', 'Semester I')->value('id');

        $courseData = [
            ['department_id' => $departments['CS'], 'code' => 'CS101', 'name' => 'Introduction to Programming', 'credit_hours' => 3],
            ['department_id' => $departments['CS'], 'code' => 'CS201', 'name' => 'Database Systems', 'credit_hours' => 3],
            ['department_id' => $departments['BA'], 'code' => 'BA101', 'name' => 'Principles of Management', 'credit_hours' => 3],
        ];
        foreach ($courseData as $course) {
            DB::table('courses')->updateOrInsert(['code' => $course['code']], $course + ['created_at' => now(), 'updated_at' => now()]);
        }
        $courses = DB::table('courses')->pluck('id', 'code');

        $assignmentData = [
            ['instructor_id' => $users['instructor@wcu.edu.et'], 'course_id' => $courses['CS101'], 'academic_semester_id' => $semesterId, 'section' => 'A', 'batch' => '2025'],
            ['instructor_id' => $users['instructor@wcu.edu.et'], 'course_id' => $courses['CS201'], 'academic_semester_id' => $semesterId, 'section' => 'A', 'batch' => '2025'],
            ['instructor_id' => $users['instructor@wcu.edu.et'], 'course_id' => $courses['BA101'], 'academic_semester_id' => $semesterId, 'section' => 'B', 'batch' => '2025'],
        ];
        foreach ($assignmentData as $assignment) {
            DB::table('course_assignments')->updateOrInsert($assignment, $assignment + ['created_at' => now(), 'updated_at' => now()]);
        }
        $assignments = DB::table('course_assignments')->where('academic_semester_id', $semesterId)->pluck('id', 'course_id');
        foreach (['student@wcu.edu.et', 'student2@wcu.edu.et'] as $email) {
            foreach (['CS101', 'CS201'] as $code) {
                DB::table('student_enrollments')->updateOrInsert([
                    'student_id' => $users[$email],
                    'course_assignment_id' => $assignments[$courses[$code]],
                ], ['created_at' => now(), 'updated_at' => now()]);
            }
        }
        DB::table('student_enrollments')->updateOrInsert([
            'student_id' => $users['business.student@wcu.edu.et'],
            'course_assignment_id' => $assignments[$courses['BA101']],
        ], ['created_at' => now(), 'updated_at' => now()]);

        $criteriaData = [
            'Teaching Methodology' => [
                'Explains course concepts clearly and effectively.',
                'Connects course content to practical examples.',
                'Uses teaching methods that support student learning.',
            ],
            'Punctuality' => [
                'Begins and ends classes on time.',
                'Attends scheduled classes regularly.',
            ],
            'Assessment and Feedback' => [
                'Explains assessment criteria before assignments and exams.',
                'Returns assessments with useful feedback in a timely manner.',
                'Assesses student work fairly and consistently.',
            ],
            'Student Engagement' => [
                'Encourages questions and student participation.',
                'Treats students respectfully and fairly.',
                'Is available to support students outside class.',
            ],
        ];
        $sort = 0;
        foreach ($criteriaData as $categoryName => $questions) {
            DB::table('criteria_categories')->updateOrInsert(['name' => $categoryName], [
                'sort_order' => ++$sort,
                'is_active' => true,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            $categoryId = DB::table('criteria_categories')->where('name', $categoryName)->value('id');
            foreach ($questions as $questionIndex => $question) {
                DB::table('criteria')->updateOrInsert(['category_id' => $categoryId, 'question' => $question], [
                    'description' => null,
                    'min_rating' => 1,
                    'max_rating' => 5,
                    'sort_order' => $questionIndex + 1,
                    'is_active' => true,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }
        }

        $this->seedSampleFile($users['student@wcu.edu.et'], 'student', 'admin', null, 'Student enrollment document', 'sample-student-document.pdf');
        $this->seedSampleFile($users['admin@wcu.edu.et'], 'admin', 'all_students', null, 'Welcome from the administration', 'wcu-student-welcome.pdf');
    }

    private function seedSampleFile(int $senderId, string $senderRole, string $recipientType, ?int $recipientId, string $title, string $originalName): void
    {
        $record = DB::table('shared_files')->where('sender_id', $senderId)->where('title', $title)->first();
        $directory = base_path('uploads/documents');
        File::ensureDirectoryExists($directory);
        $storedPath = $record?->stored_path ?? 'uploads/documents/'.Str::uuid().'.pdf';
        $absolutePath = base_path($storedPath);
        if (! File::isFile($absolutePath)) {
            File::put($absolutePath, $this->samplePdf($title));
        }
        $fileSize = File::size($absolutePath);
        if ($record === null) {
            DB::table('shared_files')->insert([
                'sender_id' => $senderId,
                'sender_role' => $senderRole,
                'recipient_type' => $recipientType,
                'recipient_id' => $recipientId,
                'title' => $title,
                'description' => 'Seeded sample document for local testing.',
                'original_name' => $originalName,
                'stored_path' => $storedPath,
                'mime_type' => 'application/pdf',
                'file_size' => $fileSize,
                'created_at' => now(),
            ]);
        } else {
            DB::table('shared_files')->where('id', $record->id)->update(['file_size' => $fileSize]);
        }
    }

    private function samplePdf(string $title): string
    {
        $text = str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], $title);
        $stream = "BT /F1 18 Tf 50 740 Td ($text) Tj ET";
        $objects = [
            '<< /Type /Catalog /Pages 2 0 R >>',
            '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
            '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
            '<< /Length '.strlen($stream)." >>\nstream\n$stream\nendstream",
            '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
        ];
        $pdf = "%PDF-1.4\n";
        $offsets = [0];
        foreach ($objects as $index => $object) {
            $offsets[] = strlen($pdf);
            $pdf .= ($index + 1)." 0 obj\n$object\nendobj\n";
        }
        $xref = strlen($pdf);
        $pdf .= 'xref'."\n0 ".(count($objects) + 1)."\n0000000000 65535 f \n";
        foreach (array_slice($offsets, 1) as $offset) {
            $pdf .= sprintf('%010d 00000 n ', $offset)."\n";
        }
        $pdf .= "trailer\n<< /Size ".(count($objects) + 1).' /Root 1 0 R >>'."\nstartxref\n$xref\n%%EOF\n";

        return $pdf;
    }
}
