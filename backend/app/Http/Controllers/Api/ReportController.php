<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class ReportController extends Controller
{
    public function export(Request $request): Response
    {
        $filters = $request->validate([
            'type' => ['required', 'in:teacher,course,department,college,participation'],
            'format' => ['required', 'in:csv,pdf'],
            'period_id' => ['nullable', 'integer', 'exists:academic_semesters,id'],
            'department_id' => ['nullable', 'integer', 'exists:departments,id'],
            'teacher_id' => ['nullable', 'integer', 'exists:users,id'],
            'course_id' => ['nullable', 'integer', 'exists:courses,id'],
        ]);

        if ($filters['type'] === 'participation') {
            $headers = ['academic_year', 'semester', 'expected', 'completed', 'pending', 'participation_rate'];
            $rows = $this->participationExportRows($filters);
        } else {
            $headers = ['scope_name', 'academic_year', 'semester', 'category', 'criterion', 'average_score', 'responses'];
            $rows = $this->ratingExportRows($filters);
        }

        $extension = $filters['format'];
        $filename = 'tpe_report_'.$filters['type'].'_'.now()->format('Ymd_His').'.'.$extension;
        if ($extension === 'csv') {
            $stream = fopen('php://temp', 'r+');
            fputcsv($stream, $headers);
            foreach ($rows as $row) {
                fputcsv($stream, array_map(fn ($header) => $row[$header] ?? '', $headers));
            }
            rewind($stream);
            $content = stream_get_contents($stream);
            fclose($stream);

            return response($content, 200, [
                'Content-Type' => 'text/csv; charset=UTF-8',
                'Content-Disposition' => 'attachment; filename="'.$filename.'"',
                'X-Content-Type-Options' => 'nosniff',
            ]);
        }

        $lines = [implode(' | ', $headers)];
        foreach ($rows as $row) {
            $lines[] = implode(' | ', array_map(fn ($header) => (string) ($row[$header] ?? ''), $headers));
        }
        if (count($lines) === 1) {
            $lines[] = 'No matching records.';
        }

        return response($this->makePdf($lines), 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'attachment; filename="'.$filename.'"',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    private function ratingExportRows(array $filters): array
    {
        $qualifyingAssignmentIds = DB::table('course_assignments as threshold_assignment')
            ->join('academic_semesters as threshold_semester', 'threshold_semester.id', '=', 'threshold_assignment.academic_semester_id')
            ->leftJoin('evaluations as threshold_evaluation', 'threshold_evaluation.course_assignment_id', '=', 'threshold_assignment.id')
            ->groupBy('threshold_assignment.id', 'threshold_semester.min_response_threshold')
            ->havingRaw('COUNT(threshold_evaluation.id) >= threshold_semester.min_response_threshold')
            ->select('threshold_assignment.id');

        $query = DB::table('evaluation_ratings as rating')
            ->join('evaluations as evaluation', 'evaluation.id', '=', 'rating.evaluation_id')
            ->join('course_assignments as assignment', 'assignment.id', '=', 'evaluation.course_assignment_id')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('departments', 'departments.id', '=', 'courses.department_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->join('criteria', 'criteria.id', '=', 'rating.criterion_id')
            ->join('criteria_categories as category', 'category.id', '=', 'criteria.category_id')
            ->whereIn('assignment.id', $qualifyingAssignmentIds)
            ->when(isset($filters['period_id']), fn ($query) => $query->where('assignment.academic_semester_id', $filters['period_id']))
            ->when(isset($filters['department_id']), fn ($query) => $query->where('courses.department_id', $filters['department_id']))
            ->when(isset($filters['teacher_id']), fn ($query) => $query->where('assignment.instructor_id', $filters['teacher_id']))
            ->when(isset($filters['course_id']), fn ($query) => $query->where('assignment.course_id', $filters['course_id']))
            ->select([
                'semester.academic_year', 'semester.semester',
                'category.name as category', 'criteria.question as criterion',
            ])
            ->selectRaw('ROUND(AVG(rating.score), 2) as average_score')
            ->selectRaw('COUNT(DISTINCT evaluation.id) as responses')
            ->groupBy(
                'semester.id', 'semester.academic_year', 'semester.semester',
                'category.id', 'category.name', 'category.sort_order',
                'criteria.id', 'criteria.question', 'criteria.sort_order'
            )
            ->orderBy('semester.id')->orderBy('category.sort_order')->orderBy('criteria.sort_order');

        if ($filters['type'] === 'teacher') {
            $query->addSelect('instructor.name as scope_name')->groupBy('instructor.id', 'instructor.name');
        } elseif ($filters['type'] === 'course') {
            $query->addSelect('courses.name as scope_name')->groupBy('courses.id', 'courses.name');
        } elseif ($filters['type'] === 'department') {
            $query->addSelect('departments.name as scope_name')->groupBy('departments.id', 'departments.name');
        } else {
            $query->selectRaw("'Institution-wide' as scope_name");
        }

        return $query->get()->map(fn ($row) => [
            'scope_name' => $row->scope_name,
            'academic_year' => $row->academic_year,
            'semester' => $row->semester,
            'category' => $row->category,
            'criterion' => $row->criterion,
            'average_score' => round((float) $row->average_score, 2),
            'responses' => (int) $row->responses,
        ])->all();
    }

    private function participationExportRows(array $filters): array
    {
        return DB::table('course_assignments as assignment')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->leftJoin('student_enrollments as enrollment', 'enrollment.course_assignment_id', '=', 'assignment.id')
            ->leftJoin('evaluation_participations as participation', function ($join) {
                $join->on('participation.course_assignment_id', '=', 'assignment.id')
                    ->on('participation.student_id', '=', 'enrollment.student_id');
            })
            ->when(isset($filters['period_id']), fn ($query) => $query->where('assignment.academic_semester_id', $filters['period_id']))
            ->when(isset($filters['department_id']), fn ($query) => $query->where('courses.department_id', $filters['department_id']))
            ->when(isset($filters['teacher_id']), fn ($query) => $query->where('assignment.instructor_id', $filters['teacher_id']))
            ->when(isset($filters['course_id']), fn ($query) => $query->where('assignment.course_id', $filters['course_id']))
            ->groupBy('semester.id', 'semester.academic_year', 'semester.semester')
            ->orderBy('semester.id')
            ->get([
                'semester.academic_year', 'semester.semester',
                DB::raw('COUNT(DISTINCT enrollment.id) as expected'),
                DB::raw('COUNT(DISTINCT participation.id) as completed'),
            ])
            ->map(function ($row) {
                $expected = (int) $row->expected;
                $completed = (int) $row->completed;

                return [
                    'academic_year' => $row->academic_year,
                    'semester' => $row->semester,
                    'expected' => $expected,
                    'completed' => $completed,
                    'pending' => max(0, $expected - $completed),
                    'participation_rate' => $expected === 0 ? 0 : round($completed * 100 / $expected, 1),
                ];
            })->all();
    }

    private function makePdf(array $lines): string
    {
        $pages = array_chunk($lines, 55);
        $objects = [
            1 => '<< /Type /Catalog /Pages 2 0 R >>',
            3 => '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
        ];
        $pageReferences = [];

        foreach ($pages as $index => $pageLines) {
            $pageId = 4 + $index * 2;
            $contentId = $pageId + 1;
            $pageReferences[] = $pageId.' 0 R';
            $stream = "BT\n/F1 9 Tf\n40 760 Td\n12 TL\n";
            foreach ($pageLines as $line) {
                $ascii = iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $line);
                if ($ascii === false) {
                    $ascii = preg_replace('/[^\x20-\x7E]/', '?', $line) ?? '';
                }
                $escaped = str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], $ascii);
                $stream .= '('.$escaped.") Tj\nT*\n";
            }
            $stream .= 'ET';
            $objects[$pageId] = '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R >> >> /Contents '.$contentId.' 0 R >>';
            $objects[$contentId] = '<< /Length '.strlen($stream)." >>\nstream\n".$stream."\nendstream";
        }

        $objects[2] = '<< /Type /Pages /Kids ['.implode(' ', $pageReferences).'] /Count '.count($pages).' >>';
        ksort($objects);
        $pdf = "%PDF-1.4\n";
        $offsets = [0];
        foreach ($objects as $id => $object) {
            $offsets[$id] = strlen($pdf);
            $pdf .= $id." 0 obj\n".$object."\nendobj\n";
        }
        $xrefOffset = strlen($pdf);
        $pdf .= 'xref'."\n0 ".(count($objects) + 1)."\n0000000000 65535 f \n";
        for ($id = 1; $id <= count($objects); $id++) {
            $pdf .= sprintf("%010d 00000 n \n", $offsets[$id]);
        }
        $pdf .= 'trailer << /Size '.(count($objects) + 1).' /Root 1 0 R >>'."\nstartxref\n".$xrefOffset."\n%%EOF";

        return $pdf;
    }

    public function instructor(Request $request, int $id): JsonResponse
    {
        $instructor = DB::table('users')->where('id', $id)->where('role', 'instructor')->first();
        abort_if($instructor === null, 404, 'Instructor not found.');
        $viewer = $request->user();
        $authorized = $viewer->role === 'admin'
            || ($viewer->role === 'instructor' && (int) $viewer->id === $id)
            || ($viewer->role === 'department_head' && $viewer->department_id !== null
                && (int) $viewer->department_id === (int) $instructor->department_id);
        abort_unless($authorized, 403, 'You are not authorized to view this instructor report.');

        $qualifyingSemesterIds = DB::table('course_assignments as assignment')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->leftJoin('evaluations', 'evaluations.course_assignment_id', '=', 'assignment.id')
            ->where('assignment.instructor_id', $id)
            ->groupBy('assignment.academic_semester_id', 'semester.min_response_threshold')
            ->havingRaw('COUNT(evaluations.id) >= semester.min_response_threshold')
            ->pluck('assignment.academic_semester_id');
        $assignmentIds = DB::table('course_assignments')->where('instructor_id', $id)
            ->whereIn('academic_semester_id', $qualifyingSemesterIds)->pluck('id');
        $respondents = DB::table('evaluations')->whereIn('course_assignment_id', $assignmentIds)->count();
        $averages = DB::table('evaluation_ratings as rating')
            ->join('criteria', 'criteria.id', '=', 'rating.criterion_id')
            ->join('criteria_categories as category', 'category.id', '=', 'criteria.category_id')
            ->join('evaluations', 'evaluations.id', '=', 'rating.evaluation_id')
            ->whereIn('evaluations.course_assignment_id', $assignmentIds)
            ->groupBy('criteria.id', 'criteria.question', 'category.id', 'category.name', 'category.sort_order', 'criteria.sort_order')
            ->select('criteria.id as criterion_id', 'criteria.question', 'category.id as category_id', 'category.name as category',
                DB::raw('AVG(rating.score) as average_score'), DB::raw('COUNT(DISTINCT evaluations.id) as responses'))
            ->orderBy('category.sort_order')->orderBy('criteria.sort_order')->get();
        $comments = DB::table('evaluations')->whereIn('course_assignment_id', $assignmentIds)
            ->whereNotNull('comment')->where('comment', '<>', '')->orderByDesc('submitted_at')->limit(200)->pluck('comment')
            ->merge(DB::table('evaluation_ratings as rating')->join('evaluations', 'evaluations.id', '=', 'rating.evaluation_id')
                ->whereIn('evaluations.course_assignment_id', $assignmentIds)->whereNotNull('rating.comment')->where('rating.comment', '<>', '')
                ->orderByDesc('evaluations.submitted_at')->limit(200)->pluck('rating.comment'))
            ->values();

        return response()->json(['data' => [
            'instructor' => ['id' => $instructor->id, 'name' => $instructor->name],
            'overall_mean_rating' => $averages->avg('average_score') === null ? null : round((float) $averages->avg('average_score'), 2),
            'total_respondents' => $respondents,
            'criteria' => $averages->map(fn ($criterion) => [
                'criterion_id' => $criterion->criterion_id,
                'criterion' => $criterion->question,
                'category_id' => $criterion->category_id,
                'category' => $criterion->category,
                'average_score' => round((float) $criterion->average_score, 2),
                'responses' => (int) $criterion->responses,
            ]),
            'comments' => $comments,
        ]]);
    }

    public function department(Request $request, int $id): JsonResponse
    {
        $department = DB::table('departments')->find($id);
        abort_if($department === null, 404, 'Department not found.');
        $viewer = $request->user();
        abort_unless($viewer->role === 'admin' || ($viewer->role === 'department_head' && (int) $viewer->department_id === $id),
            403, 'You are not authorized to view this department report.');

        $qualifyingSemesterIds = DB::table('course_assignments as assignment')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->leftJoin('evaluations', 'evaluations.course_assignment_id', '=', 'assignment.id')
            ->where('courses.department_id', $id)
            ->groupBy('assignment.academic_semester_id', 'semester.min_response_threshold')
            ->havingRaw('COUNT(evaluations.id) >= semester.min_response_threshold')
            ->pluck('assignment.academic_semester_id');
        $assignmentIds = DB::table('course_assignments as assignment')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->where('courses.department_id', $id)
            ->whereIn('assignment.academic_semester_id', $qualifyingSemesterIds)->pluck('assignment.id');
        $respondents = DB::table('evaluations')->whereIn('course_assignment_id', $assignmentIds)->count();
        $criteria = DB::table('evaluation_ratings as rating')
            ->join('criteria', 'criteria.id', '=', 'rating.criterion_id')
            ->join('criteria_categories as category', 'category.id', '=', 'criteria.category_id')
            ->join('evaluations', 'evaluations.id', '=', 'rating.evaluation_id')
            ->whereIn('evaluations.course_assignment_id', $assignmentIds)
            ->groupBy('criteria.id', 'criteria.question', 'category.id', 'category.name', 'category.sort_order', 'criteria.sort_order')
            ->select('criteria.id as criterion_id', 'criteria.question', 'category.id as category_id', 'category.name as category',
                DB::raw('AVG(rating.score) as average_score'), DB::raw('COUNT(DISTINCT evaluations.id) as responses'))
            ->orderBy('category.sort_order')->orderBy('criteria.sort_order')->get();
        $average = $criteria->avg('average_score');
        $instructors = DB::table('course_assignments as assignment')
            ->join('courses', 'courses.id', '=', 'assignment.course_id')
            ->join('users as instructor', 'instructor.id', '=', 'assignment.instructor_id')
            ->where('courses.department_id', $id)->distinct()->orderBy('instructor.name')
            ->get(['instructor.id', 'instructor.name']);
        $comments = DB::table('evaluations')->whereIn('course_assignment_id', $assignmentIds)
            ->whereNotNull('comment')->where('comment', '<>', '')->orderByDesc('submitted_at')->limit(200)->pluck('comment')
            ->merge(DB::table('evaluation_ratings as rating')
                ->join('evaluations', 'evaluations.id', '=', 'rating.evaluation_id')
                ->whereIn('evaluations.course_assignment_id', $assignmentIds)
                ->whereNotNull('rating.comment')->where('rating.comment', '<>', '')
                ->orderByDesc('evaluations.submitted_at')->limit(200)->pluck('rating.comment'))
            ->values();

        return response()->json(['data' => [
            'department' => ['id' => $department->id, 'name' => $department->name, 'code' => $department->code],
            'overall_mean_rating' => $average === null ? null : round((float) $average, 2),
            'total_respondents' => $respondents,
            'criteria' => $criteria->map(fn ($criterion) => [
                'criterion_id' => $criterion->criterion_id,
                'criterion' => $criterion->question,
                'category_id' => $criterion->category_id,
                'category' => $criterion->category,
                'average_score' => round((float) $criterion->average_score, 2),
                'responses' => (int) $criterion->responses,
            ]),
            'instructors' => $instructors,
            'comments' => $comments,
        ]]);
    }

    public function me(Request $request): JsonResponse
    {
        abort_unless($request->user()->role === 'instructor', 403, 'Only instructors can view their results.');
        $periods = DB::table('course_assignments as assignment')
            ->join('academic_semesters as semester', 'semester.id', '=', 'assignment.academic_semester_id')
            ->where('assignment.instructor_id', $request->user()->id)
            ->select('semester.id as period_id', 'semester.academic_year', 'semester.semester')
            ->addSelect('semester.min_response_threshold')
            ->distinct()->orderByDesc('semester.id')->get();

        $results = $periods->map(function ($period) use ($request) {
            $assignmentIds = DB::table('course_assignments')->where('instructor_id', $request->user()->id)
                ->where('academic_semester_id', $period->period_id)->pluck('id');
            $total = DB::table('evaluations')->whereIn('course_assignment_id', $assignmentIds)->count();
            if ($total < $period->min_response_threshold) {
                return null;
            }

            $rows = DB::table('evaluation_ratings as rating')
                ->join('criteria', 'criteria.id', '=', 'rating.criterion_id')
                ->join('criteria_categories as category', 'category.id', '=', 'criteria.category_id')
                ->join('evaluations', 'evaluations.id', '=', 'rating.evaluation_id')
                ->whereIn('evaluations.course_assignment_id', $assignmentIds)
                ->groupBy('category.id', 'category.name')
                ->select('category.id as category_id', 'category.name as category_name', DB::raw('AVG(rating.score) as average_score'), DB::raw('COUNT(DISTINCT evaluations.id) as number_of_responses'))
                ->get();

            return [
                'period_id' => $period->period_id,
                'academic_year' => $period->academic_year,
                'semester' => $period->semester,
                'overall_score' => $rows->avg('average_score') === null ? 0 : round((float) $rows->avg('average_score'), 2),
                'total_weight' => 100,
                'categories' => $rows->map(fn ($row) => [
                    'category_id' => $row->category_id,
                    'category_name' => $row->category_name,
                    'average_score' => round((float) $row->average_score, 2),
                    'average_percentage' => round((float) $row->average_score * 20, 2),
                    'number_of_responses' => (int) $row->number_of_responses,
                ]),
                'total_respondents' => $total,
            ];
        })->filter()->values();

        return response()->json(['data' => $results]);
    }
}
