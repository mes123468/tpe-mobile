<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class EvaluationController extends Controller
{
    public function activePeriod(): JsonResponse
    {
        $period = DB::table('academic_semesters')->where('is_active', true)->where('status', 'open')->first();

        return response()->json(['data' => $period]);
    }

    public function form(Request $request): JsonResponse
    {
        $period = DB::table('academic_semesters')->where('is_active', true)->where('status', 'open')->first();
        $categories = DB::table('criteria_categories')->where('is_active', true)->orderBy('sort_order')->get()
            ->map(function ($category) {
                $category->criteria = DB::table('criteria')->where('category_id', $category->id)
                    ->where('is_active', true)->orderBy('sort_order')->get();

                return $category;
            });
        $teacherCourses = [];
        if ($period !== null && $request->user()->role === 'student') {
            $teacherCourses = DB::table('student_enrollments as enrollment')
                ->join('course_assignments as assignment', 'assignment.id', '=', 'enrollment.course_assignment_id')
                ->join('courses', 'courses.id', '=', 'assignment.course_id')
                ->join('departments', 'departments.id', '=', 'courses.department_id')
                ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
                ->where('enrollment.student_id', $request->user()->id)
                ->where('assignment.academic_semester_id', $period->id)
                ->orderBy('courses.code')->orderBy('assignment.id')
                ->get([
                    'assignment.id as assignment_id', 'assignment.instructor_id', 'courses.id as course_id',
                    'courses.code as course_code', 'courses.name as course_name', 'departments.id as department_id',
                    'departments.name as department_name', 'departments.code as department_code', 'instructor.name as instructor_name',
                ])
                ->map(fn ($row) => [
                    'course_id' => (int) $row->course_id,
                    'course_assignment_id' => (int) $row->assignment_id,
                    'course' => [
                        'id' => (int) $row->course_id,
                        'code' => $row->course_code,
                        'name' => $row->course_name,
                        'department' => [
                            'id' => (int) $row->department_id,
                            'name' => $row->department_name,
                            'code' => $row->department_code,
                        ],
                    ],
                    'teachers' => [[
                        'id' => (int) $row->instructor_id,
                        'name' => $row->instructor_name,
                        'course_assignment_id' => (int) $row->assignment_id,
                    ]],
                ])->all();
        }

        return response()->json(['data' => [
            'period' => $period,
            'categories' => $categories,
            'teacher_courses' => $teacherCourses,
        ]]);
    }

    public function pending(Request $request): JsonResponse
    {
        $student = $request->user();
        abort_unless($student->role === 'student', 403, 'Only students can view pending evaluations.');

        $active = DB::table('academic_semesters')->where('is_active', true)->where('status', 'open')->first();
        if ($active === null) {
            return response()->json(['data' => []]);
        }

        $assignments = DB::table('student_enrollments as enrollment')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'enrollment.course_assignment_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->join('departments', 'departments.id', '=', 'courses.department_id')
            ->join('academic_semesters', 'academic_semesters.id', '=', 'assignment.academic_semester_id')
            ->where('enrollment.student_id', $student->id)
            ->where('assignment.academic_semester_id', $active->id)
            ->whereNotExists(fn (Builder $query) => $query->selectRaw('1')->from('evaluation_participations as participation')
                ->whereColumn('participation.course_assignment_id', 'assignment.id')->where('participation.student_id', $student->id))
            ->select('assignment.id as assignment_id', 'assignment.instructor_id', 'assignment.course_id', 'assignment.section', 'assignment.batch',
                'courses.code as course_code', 'courses.name as course_name', 'instructor.name as instructor_name',
                'departments.name as department_name', 'departments.code as department_code', 'academic_semesters.id as evaluation_period_id',
                'academic_semesters.semester')
            ->orderBy('courses.code')->get()
            ->map(fn ($row) => $this->presentAssignment($row, 'pending'));

        return response()->json(['data' => $assignments]);
    }

    public function submitted(Request $request): JsonResponse
    {
        abort_unless($request->user()->role === 'student', 403, 'Only students can view submitted evaluations.');
        $rows = DB::table('evaluation_participations as participation')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'participation.course_assignment_id')
            ->join('academic_semesters', 'academic_semesters.id', '=', 'assignment.academic_semester_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->join('departments', 'departments.id', '=', 'courses.department_id')
            ->where('participation.student_id', $request->user()->id)
            ->select('assignment.id as assignment_id', 'assignment.instructor_id', 'assignment.course_id', 'assignment.section', 'assignment.batch',
                'courses.code as course_code', 'courses.name as course_name', 'instructor.name as instructor_name',
                'departments.name as department_name', 'departments.code as department_code', 'academic_semesters.id as evaluation_period_id',
                'academic_semesters.semester', 'participation.submitted_at')
            ->orderByDesc('participation.submitted_at')->get()
            ->map(fn ($row) => $this->presentAssignment($row, 'submitted'));

        return response()->json(['data' => $rows]);
    }

    public function submit(Request $request): JsonResponse
    {
        abort_unless($request->user()->role === 'student', 403, 'Only students can submit evaluations.');
        $data = $request->validate([
            'teacher_id' => ['nullable', 'integer'],
            'instructor_id' => ['nullable', 'integer'],
            'course_id' => ['required', 'integer'],
            'course_assignment_id' => ['nullable', 'integer'],
            'evaluation_period_id' => ['nullable', 'integer'],
            'comments' => ['nullable', 'string', 'max:5000'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.criterion_id' => ['required', 'integer', 'distinct', 'exists:criteria,id'],
            'items.*.score' => ['required', 'integer', 'between:1,5'],
            'items.*.comment' => ['nullable', 'string', 'max:2000'],
        ]);

        return $this->storeSubmission($data, $request->user());
    }

    public function sync(Request $request): JsonResponse
    {
        abort_unless($request->user()->role === 'student', 403, 'Only students can synchronize evaluations.');
        $data = $request->validate([
            'evaluations' => ['required', 'array', 'max:50'],
            'evaluations.*' => ['required', 'array'],
        ]);
        $results = [];
        foreach ($data['evaluations'] as $evaluation) {
            $validator = validator($evaluation, [
                'teacher_id' => ['nullable', 'integer'],
                'instructor_id' => ['nullable', 'integer'],
                'course_id' => ['required', 'integer'],
                'course_assignment_id' => ['nullable', 'integer'],
                'evaluation_period_id' => ['nullable', 'integer'],
                'comments' => ['nullable', 'string', 'max:5000'],
                'items' => ['required', 'array', 'min:1'],
                'items.*.criterion_id' => ['required', 'integer', 'distinct', 'exists:criteria,id'],
                'items.*.score' => ['required', 'integer', 'between:1,5'],
                'items.*.comment' => ['nullable', 'string', 'max:2000'],
            ]);
            if ($validator->fails()) {
                throw new ValidationException($validator);
            }
            $response = $this->storeSubmission($validator->validated(), $request->user());
            $results[] = $response->getData(true)['data'] ?? $response->getData(true);
        }

        return response()->json(['data' => $results]);
    }

    private function storeSubmission(array $data, User $student): JsonResponse
    {
        $activeSemesterId = DB::table('academic_semesters')
            ->where('is_active', true)->where('status', 'open')->value('id');
        if ($activeSemesterId === null) {
            return response()->json(['message' => 'There is no active evaluation period.'], 422);
        }
        $semesterId = (int) ($data['evaluation_period_id'] ?? $activeSemesterId);
        if ($semesterId !== (int) $activeSemesterId) {
            return response()->json(['message' => 'Evaluations can only be submitted during the active period.'], 422);
        }

        $assignmentQuery = DB::table('course_assignments')->where('course_id', $data['course_id'])
            ->where('academic_semester_id', $semesterId);
        if (! empty($data['course_assignment_id'])) {
            $assignmentQuery->where('id', $data['course_assignment_id']);
        }
        $instructorId = $data['instructor_id'] ?? $data['teacher_id'] ?? null;
        if ($instructorId !== null) {
            $assignmentQuery->where('instructor_id', $instructorId);
        }
        $assignment = $assignmentQuery->first();
        if ($assignment === null) {
            return response()->json(['message' => 'The course assignment is not available in this evaluation period.'], 422);
        }

        $itemIds = collect($data['items'])->pluck('criterion_id')->map(fn ($id) => (int) $id)->unique();
        $validIds = DB::table('criteria')->where('is_active', true)->whereIn('id', $itemIds)->pluck('id')->map(fn ($id) => (int) $id);
        if ($validIds->count() !== $itemIds->count()) {
            return response()->json(['message' => 'One or more criteria are inactive or invalid.'], 422);
        }

        $submission = DB::transaction(function () use ($student, $assignment, $data) {
            $enrollment = DB::table('student_enrollments')->where('student_id', $student->id)
                ->where('course_assignment_id', $assignment->id)->lockForUpdate()->first();
            if ($enrollment === null) {
                return 'not_enrolled';
            }

            if (DB::table('evaluation_participations')->where('student_id', $student->id)
                ->where('course_assignment_id', $assignment->id)->exists()) {
                return 'duplicate';
            }

            $now = now();
            $evaluationId = DB::table('evaluations')->insertGetId([
                'course_assignment_id' => $assignment->id,
                'comment' => $data['comments'] ?? null,
                'submitted_at' => $now,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
            foreach ($data['items'] as $item) {
                DB::table('evaluation_ratings')->insert([
                    'evaluation_id' => $evaluationId,
                    'criterion_id' => $item['criterion_id'],
                    'score' => $item['score'],
                    'comment' => $item['comment'] ?? null,
                    'created_at' => $now,
                    'updated_at' => $now,
                ]);
            }
            DB::table('evaluation_participations')->insert([
                'student_id' => $student->id,
                'course_assignment_id' => $assignment->id,
                'status' => 'submitted',
                'submitted_at' => $now,
            ]);

            return ['id' => $assignment->id, 'status' => 'submitted', 'submitted_at' => $now->toISOString()];
        }, 3);

        if ($submission === 'not_enrolled') {
            return response()->json(['message' => 'You are not enrolled in this course assignment.'], 403);
        }
        if ($submission === 'duplicate') {
            return response()->json(['message' => 'An evaluation has already been submitted for this course assignment.', 'data' => ['status' => 'duplicate']], 409);
        }

        return response()->json(['data' => $submission], 201);
    }

    private function presentAssignment(object $row, string $status): array
    {
        $department = ['name' => $row->department_name, 'code' => $row->department_code];

        return [
            'id' => $row->assignment_id,
            'course_assignment_id' => $row->assignment_id,
            'teacher_id' => $row->instructor_id,
            'course_id' => $row->course_id,
            'evaluation_period_id' => $row->evaluation_period_id,
            'teacher' => ['id' => $row->instructor_id, 'name' => $row->instructor_name],
            'course' => ['id' => $row->course_id, 'code' => $row->course_code, 'name' => $row->course_name, 'department' => $department],
            'department' => $department,
            'college' => null,
            'semester' => $row->semester,
            'section' => $row->section,
            'batch' => $row->batch,
            'evaluation_type' => 'student',
            'status' => $status,
            'submitted_at' => $row->submitted_at ?? null,
        ];
    }
}