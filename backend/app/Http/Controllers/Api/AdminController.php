<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\FirebasePushService;
use App\Support\UserPresenter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AdminController extends Controller
{
    public function users(Request $request): JsonResponse
    {
        $query = User::query()->with('department')->orderBy('name');
        if ($search = $request->string('search')->toString()) {
            $query->where(fn ($users) => $users->where('name', 'like', "%$search%")
                ->orWhere('email', 'like', "%$search%")
                ->orWhere('employee_or_student_id', 'like', "%$search%"));
        }
        if ($role = $request->query('role')) {
            $query->where('role', $role);
        }
        if ($departmentId = $request->query('department_id')) {
            $query->where('department_id', $departmentId);
        }
        $page = $query->paginate(50);

        return response()->json(['data' => $page->getCollection()->map(fn (User $user) => UserPresenter::present($user)), 'meta' => ['total' => $page->total(), 'current_page' => $page->currentPage()]]);
    }

    public function createUser(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:10'],
            'role' => ['required', 'in:student,instructor,department_head,admin'],
            'department_id' => ['nullable', 'integer', 'exists:departments,id'],
            'phone' => ['nullable', 'string', 'max:40'],
            'employee_or_student_id' => ['nullable', 'string', 'max:100', 'unique:users,employee_or_student_id'],
        ]);
        $data['password'] = Hash::make($data['password']);
        $user = User::query()->create($data);

        return response()->json(['data' => UserPresenter::present($user)], 201);
    }

    public function updateUser(Request $request, int $id): JsonResponse
    {
        $user = User::query()->findOrFail($id);
        $data = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:150'],
            'email' => ['sometimes', 'required', 'email', 'max:255', 'unique:users,email,'.$id],
            'password' => ['sometimes', 'required', 'string', 'min:10'],
            'role' => ['sometimes', 'required', 'in:student,instructor,department_head,admin'],
            'department_id' => ['nullable', 'integer', 'exists:departments,id'],
            'phone' => ['nullable', 'string', 'max:40'],
            'employee_or_student_id' => ['nullable', 'string', 'max:100', 'unique:users,employee_or_student_id,'.$id],
            'is_active' => ['sometimes', 'boolean'],
        ]);
        if (isset($data['password'])) {
            $data['password'] = Hash::make($data['password']);
        }
        $user->fill($data)->save();

        return response()->json(['data' => UserPresenter::present($user)]);
    }

    public function deactivateUser(int $id): JsonResponse
    {
        $user = User::query()->findOrFail($id);
        $user->update(['is_active' => false]);

        return response()->json(['message' => 'User deactivated.']);
    }

    public function departments(Request $request): JsonResponse
    {
        $query = DB::table('departments')->orderBy('name');
        if ($search = $request->query('search')) {
            $query->where('name', 'like', '%'.$search.'%');
        }
        $items = $query->get();

        return response()->json(['data' => $items, 'meta' => ['total' => $items->count()]]);
    }

    public function createDepartment(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:departments,name'],
            'code' => ['required', 'string', 'max:30', 'unique:departments,code'],
        ]);
        $id = DB::table('departments')->insertGetId($data + ['created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('departments')->find($id)], 201);
    }

    public function updateDepartment(Request $request, int $id): JsonResponse
    {
        abort_if(DB::table('departments')->where('id', $id)->doesntExist(), 404, 'Department not found.');
        $data = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:150', 'unique:departments,name,'.$id],
            'code' => ['sometimes', 'required', 'string', 'max:30', 'unique:departments,code,'.$id],
        ]);
        DB::table('departments')->where('id', $id)->update($data + ['updated_at' => now()]);

        return response()->json(['data' => DB::table('departments')->find($id)]);
    }

    public function courses(Request $request): JsonResponse
    {
        $query = DB::table('courses')->join('departments', 'departments.id', '=', 'courses.department_id')->orderBy('courses.code');
        if ($departmentId = $request->query('department_id')) {
            $query->where('courses.department_id', $departmentId);
        }
        if ($search = $request->query('search')) {
            $query->where(fn ($q) => $q->where('courses.name', 'like', '%'.$search.'%')->orWhere('courses.code', 'like', '%'.$search.'%'));
        }
        $items = $query->get(['courses.*', 'departments.name as department', 'departments.code as department_code']);

        return response()->json(['data' => $items, 'meta' => ['total' => $items->count()]]);
    }

    public function createCourse(Request $request): JsonResponse
    {
        $data = $request->validate([
            'department_id' => ['required', 'integer', 'exists:departments,id'],
            'code' => ['required', 'string', 'max:40', 'unique:courses,code'],
            'name' => ['required', 'string', 'max:200'],
            'credit_hours' => ['sometimes', 'integer', 'between:1,20'],
        ]);
        $id = DB::table('courses')->insertGetId($data + ['created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('courses')->find($id)], 201);
    }

    public function updateCourse(Request $request, int $id): JsonResponse
    {
        abort_if(DB::table('courses')->where('id', $id)->doesntExist(), 404, 'Course not found.');
        $data = $request->validate([
            'department_id' => ['sometimes', 'integer', 'exists:departments,id'],
            'code' => ['sometimes', 'required', 'string', 'max:40', 'unique:courses,code,'.$id],
            'name' => ['sometimes', 'required', 'string', 'max:200'],
            'credit_hours' => ['sometimes', 'integer', 'between:1,20'],
        ]);
        DB::table('courses')->where('id', $id)->update($data + ['updated_at' => now()]);

        return response()->json(['data' => DB::table('courses')->find($id)]);
    }

    public function assignments(Request $request): JsonResponse
    {
        $query = DB::table('course_assignments as assignment')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->orderBy('courses.code');
        if ($semesterId = $request->query('academic_semester_id')) {
            $query->where('assignment.academic_semester_id', $semesterId);
        }
        if ($departmentId = $request->query('department_id')) {
            $query->where('courses.department_id', $departmentId);
        }

        return response()->json(['data' => $query->get([
            'assignment.*', 'courses.code as course_code', 'courses.name as course_name',
            'instructor.name as instructor_name', 'semester.academic_year', 'semester.semester',
        ])]);
    }

    public function createAssignment(Request $request): JsonResponse
    {
        $data = $request->validate([
            'instructor_id' => ['required', 'integer', 'exists:users,id'],
            'course_id' => ['required', 'integer', 'exists:courses,id'],
            'academic_semester_id' => ['required', 'integer', 'exists:academic_semesters,id'],
            'section' => ['sometimes', 'string', 'max:30'],
            'batch' => ['nullable', 'string', 'max:30'],
        ]);
        abort_unless(DB::table('users')->where('id', $data['instructor_id'])->where('role', 'instructor')->exists(),
            422, 'The assigned user must have the instructor role.');
        $id = DB::table('course_assignments')->insertGetId($data + ['section' => 'A', 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('course_assignments')->find($id)], 201);
    }

    public function enrollments(Request $request): JsonResponse
    {
        $query = DB::table('student_enrollments as enrollment')
            ->join('users as student', 'student.id', '=', 'enrollment.student_id')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'enrollment.course_assignment_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')->orderBy('student.name');
        if ($studentId = $request->query('student_id')) {
            $query->where('enrollment.student_id', $studentId);
        }
        if ($assignmentId = $request->query('course_assignment_id')) {
            $query->where('enrollment.course_assignment_id', $assignmentId);
        }

        return response()->json(['data' => $query->get([
            'enrollment.*', 'student.name as student_name', 'student.email as student_email',
            'courses.code as course_code', 'courses.name as course_name',
        ])]);
    }

    public function createEnrollment(Request $request): JsonResponse
    {
        $data = $request->validate([
            'student_id' => ['required', 'integer', 'exists:users,id'],
            'course_assignment_id' => ['required', 'integer', 'exists:course_assignments,id'],
        ]);
        abort_unless(DB::table('users')->where('id', $data['student_id'])->where('role', 'student')->exists(),
            422, 'The enrolled user must have the student role.');
        $exists = DB::table('student_enrollments')->where($data)->exists();
        if ($exists) {
            return response()->json(['message' => 'The student is already enrolled.'], 409);
        }
        $id = DB::table('student_enrollments')->insertGetId($data + ['created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('student_enrollments')->find($id)], 201);
    }

    public function colleges(): JsonResponse
    {
        return response()->json(['data' => []]);
    }

    public function periods(): JsonResponse
    {
        return response()->json(['data' => DB::table('academic_semesters')->orderByDesc('id')->get(), 'meta' => ['total' => DB::table('academic_semesters')->count()]]);
    }

    public function createPeriod(Request $request): JsonResponse
    {
        $data = $request->validate([
            'academic_year' => ['required', 'string', 'max:20'],
            'semester' => ['required', 'string', 'max:40'],
            'start_date' => ['required', 'date'],
            'end_date' => ['required', 'date', 'after_or_equal:start_date'],
            'min_response_threshold' => ['sometimes', 'integer', 'min:1', 'max:1000'],
        ]);
        $id = DB::table('academic_semesters')->insertGetId($data + ['status' => 'draft', 'is_active' => false, 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('academic_semesters')->find($id)], 201);
    }

    public function setPeriodStatus(int $id, string $status): JsonResponse
    {
        abort_unless(in_array($status, ['open', 'closed', 'published'], true), 422, 'Invalid period status.');
        $period = DB::table('academic_semesters')->find($id);
        abort_if($period === null, 404, 'Academic semester not found.');
        DB::transaction(function () use ($id, $status) {
            if ($status === 'open') {
                DB::table('academic_semesters')->where('is_active', true)->update(['is_active' => false, 'updated_at' => now()]);
            }
            DB::table('academic_semesters')->where('id', $id)->update([
                'status' => $status,
                'is_active' => $status === 'open',
                'updated_at' => now(),
            ]);
        });
        if ($period->status !== $status) {
            $this->notifyPeriodUsers($period, $status);
        }

        return response()->json(['data' => DB::table('academic_semesters')->find($id)]);
    }

    private function notifyPeriodUsers(object $period, string $status): void
    {
        if ($status === 'open') {
            $recipientIds = DB::table('student_enrollments as enrollment')
                ->join('course_assignments as assignment', 'assignment.id', '=', 'enrollment.course_assignment_id')
                ->join('users as recipient', 'recipient.id', '=', 'enrollment.student_id')
                ->where('assignment.academic_semester_id', $period->id)
                ->where('recipient.role', 'student')->where('recipient.is_active', true)
                ->distinct()->pluck('recipient.id');
            $title = 'Evaluation period opened';
            $body = 'Evaluations are open for '.$period->academic_year.' '.$period->semester.'.';
        } elseif ($status === 'published') {
            $recipientIds = DB::table('course_assignments as assignment')
                ->join('users as recipient', 'recipient.id', '=', 'assignment.instructor_id')
                ->where('assignment.academic_semester_id', $period->id)
                ->where('recipient.role', 'instructor')->where('recipient.is_active', true)
                ->distinct()->pluck('recipient.id');
            $title = 'Evaluation results published';
            $body = 'Results are available for '.$period->academic_year.' '.$period->semester.'.';
        } else {
            return;
        }

        if ($recipientIds->isEmpty()) {
            return;
        }
        $now = now();
        DB::table('notifications')->insert($recipientIds->map(fn ($userId) => [
            'user_id' => $userId,
            'title' => $title,
            'body' => $body,
            'type' => 'evaluation',
            'data' => json_encode(['period_id' => (int) $period->id]),
            'is_read' => false,
            'created_at' => $now,
            'updated_at' => $now,
        ])->all());

        app(FirebasePushService::class)->sendToUsers($recipientIds->all(), $title, $body, [
            'type' => 'evaluation',
            'period_id' => (string) $period->id,
        ]);
    }

    public function participation(): JsonResponse
    {
        $expected = DB::table('student_enrollments as enrollment')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'enrollment.course_assignment_id')
            ->join('academic_semesters', 'academic_semesters.id', '=', 'assignment.academic_semester_id')
            ->where('academic_semesters.is_active', true)->count();
        $completed = DB::table('evaluation_participations as participation')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'participation.course_assignment_id')
            ->join('academic_semesters', 'academic_semesters.id', '=', 'assignment.academic_semester_id')
            ->where('academic_semesters.is_active', true)->count();

        return response()->json(['data' => [
            'expected' => $expected,
            'completed' => $completed,
            'pending' => max(0, $expected - $completed),
            'participation_rate' => $expected === 0 ? 0 : round($completed * 100 / $expected, 1),
        ]]);
    }

    public function evaluationRatings(): JsonResponse
    {
        $qualifyingAssignmentIds = DB::table('course_assignments as threshold_assignment')
            ->join('academic_semesters as threshold_semester', 'threshold_semester.id', '=', 'threshold_assignment.academic_semester_id')
            ->leftJoin('evaluations as threshold_evaluation', 'threshold_evaluation.course_assignment_id', '=', 'threshold_assignment.id')
            ->groupBy('threshold_assignment.id', 'threshold_semester.min_response_threshold')
            ->havingRaw('COUNT(threshold_evaluation.id) >= threshold_semester.min_response_threshold')
            ->select('threshold_assignment.id');

        $page = DB::table('evaluations as evaluation')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'evaluation.course_assignment_id')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('departments', 'departments.id', '=', 'courses.department_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->whereIn('assignment.id', $qualifyingAssignmentIds)
            ->orderByDesc('evaluation.submitted_at')
            ->select([
                'evaluation.id', 'evaluation.comment',
                'instructor.id as instructor_id', 'instructor.name as instructor_name',
                'courses.code as course_code', 'courses.name as course_name',
                'departments.name as department_name', 'semester.academic_year', 'semester.semester',
            ])
            ->paginate(20);

        $evaluationIds = $page->getCollection()->pluck('id');
        $ratings = DB::table('evaluation_ratings as rating')
            ->join('criteria', 'criteria.id', '=', 'rating.criterion_id')
            ->join('criteria_categories as category', 'category.id', '=', 'criteria.category_id')
            ->whereIn('rating.evaluation_id', $evaluationIds)
            ->orderBy('category.sort_order')->orderBy('criteria.sort_order')
            ->get([
                'rating.evaluation_id', 'rating.score', 'rating.comment', 'criteria.max_rating',
                'criteria.question as criterion', 'category.name as category',
            ])
            ->groupBy('evaluation_id');

        $data = $page->getCollection()->map(fn ($evaluation) => [
            'id' => (int) $evaluation->id,
            'teacher' => ['id' => (int) $evaluation->instructor_id, 'name' => $evaluation->instructor_name],
            'course' => ['code' => $evaluation->course_code, 'name' => $evaluation->course_name],
            'department' => $evaluation->department_name,
            'academic_year' => $evaluation->academic_year,
            'semester' => $evaluation->semester,
            'comments' => $evaluation->comment,
            'ratings' => ($ratings->get($evaluation->id) ?? collect())->map(fn ($rating) => [
                'score' => (int) $rating->score,
                'max_score' => (int) $rating->max_rating,
                'criterion' => $rating->criterion,
                'category' => $rating->category,
                'comment' => $rating->comment,
            ])->values(),
        ])->values();

        return response()->json(['data' => $data, 'meta' => [
            'total' => $page->total(),
            'current_page' => $page->currentPage(),
            'last_page' => $page->lastPage(),
            'per_page' => $page->perPage(),
        ]]);
    }

    public function auditLogs(): JsonResponse
    {
        return response()->json(['data' => [], 'meta' => ['total' => 0]]);
    }
}
