<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class FileController extends Controller
{

    public function upload(Request $request): JsonResponse
    {
        $user = $request->user();
        abort_unless(in_array($user->role, ['student', 'admin'], true), 403, 'Only students and admins can upload files.');
        $data = $request->validate([
            'file' => ['required', 'file', 'max:20480', 'mimes:pdf,doc,docx,xls,xlsx,jpg,png,zip'],
            'title' => ['nullable', 'string', 'max:200'],
            'description' => ['nullable', 'string', 'max:5000'],
            'recipient_type' => [$user->role === 'admin' ? 'required' : 'nullable', 'in:student,department,all_students'],
            'recipient_id' => ['nullable', 'integer'],
        ]);
        $recipientType = $user->role === 'student' ? 'admin' : $data['recipient_type'];
        $recipientId = null;

        if ($recipientType === 'student') {
            $recipient = DB::table('users')->where('id', $data['recipient_id'] ?? null)->where('role', 'student')->first();
            abort_if($recipient === null, 422, 'Select an existing student recipient.');
            $recipientId = $recipient->id;
        } elseif ($recipientType === 'department') {
            $department = DB::table('departments')->find($data['recipient_id'] ?? null);
            abort_if($department === null, 422, 'Select an existing department.');
            $recipientId = $department->id;
        }

        $file = $request->file('file');
        $originalName = mb_substr(basename($file->getClientOriginalName()), 0, 255);
        $extension = strtolower($file->getClientOriginalExtension());
        $mimeType = $file->getMimeType() ?: 'application/octet-stream';
        $fileSize = $file->getSize();
        $storedName = Str::uuid().'.'.$extension;
        $directory = base_path('uploads/documents');
        File::ensureDirectoryExists($directory);
        $file->move($directory, $storedName);
        $storedPath = 'uploads/documents/'.$storedName;

        try {
            $id = DB::table('shared_files')->insertGetId([
                'sender_id' => $user->id,
                'sender_role' => $user->role,
                'recipient_type' => $recipientType,
                'recipient_id' => $recipientId,
                'title' => $data['title'] ?? pathinfo($originalName, PATHINFO_FILENAME),
                'description' => $data['description'] ?? null,
                'original_name' => $originalName,
                'stored_path' => $storedPath,
                'mime_type' => $mimeType,
                'file_size' => $fileSize,
                'created_at' => now(),
            ]);
        } catch (\Throwable $exception) {
            File::delete($directory.DIRECTORY_SEPARATOR.$storedName);
            throw $exception;
        }

        return response()->json(['data' => $this->present(DB::table('shared_files')->find($id), $user->name)], 201);
    }

    public function inbox(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = DB::table('shared_files as files')->join('users as sender', 'sender.id', '=', 'files.sender_id');
        if ($user->role === 'admin') {
            $query->where('files.sender_role', 'student');
        } elseif ($user->role === 'student') {
            $query->where(function ($recipients) use ($user) {
                $recipients->where(fn ($specific) => $specific->where('files.recipient_type', 'student')->where('files.recipient_id', $user->id))
                    ->orWhere(fn ($department) => $department->where('files.recipient_type', 'department')->where('files.recipient_id', $user->department_id))
                    ->orWhere('files.recipient_type', 'all_students');
            });
        } else {
            return response()->json(['data' => []]);
        }

        $items = $query->orderByDesc('files.created_at')->select('files.*', 'sender.name as sender_name')->get()
            ->map(fn ($file) => $this->present($file, $file->sender_name));

        return response()->json(['data' => $items]);
    }

    public function sent(Request $request): JsonResponse
    {
        $items = DB::table('shared_files as files')->join('users as sender', 'sender.id', '=', 'files.sender_id')
            ->where('files.sender_id', $request->user()->id)->orderByDesc('files.created_at')
            ->select('files.*', 'sender.name as sender_name')->get()
            ->map(fn ($file) => $this->present($file, $file->sender_name));

        return response()->json(['data' => $items]);
    }

    public function download(Request $request, int $id): BinaryFileResponse|JsonResponse
    {
        $file = DB::table('shared_files')->find($id);
        abort_if($file === null, 404, 'File not found.');
        abort_unless($this->canAccess($request, $file), 403, 'You are not authorized to download this file.');
        $path = $this->absolutePath($file->stored_path);
        abort_unless(File::isFile($path), 404, 'The file is no longer available.');

        return response()->download($path, $file->original_name, [
            'Content-Type' => $file->mime_type,
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $file = DB::table('shared_files')->find($id);
        abort_if($file === null, 404, 'File not found.');
        abort_unless($request->user()->role === 'admin' || $file->sender_id === $request->user()->id,
            403, 'Only the sender or an admin can delete this file.');

        $path = $this->absolutePath($file->stored_path);
        DB::table('shared_files')->where('id', $id)->delete();
        if (File::isFile($path)) {
            File::delete($path);
        }

        return response()->json(['message' => 'File deleted.']);
    }

    private function canAccess(Request $request, object $file): bool
    {
        $user = $request->user();
        if ((int) $file->sender_id === (int) $user->id) {
            return true;
        }
        if ($user->role === 'admin') {
            return $file->sender_role === 'student';
        }
        if ($user->role !== 'student') {
            return false;
        }

        return ($file->recipient_type === 'student' && (int) $file->recipient_id === (int) $user->id)
            || ($file->recipient_type === 'department' && $user->department_id !== null && (int) $file->recipient_id === (int) $user->department_id)
            || $file->recipient_type === 'all_students';
    }

    private function absolutePath(string $relativePath): string
    {
        $name = basename($relativePath);

        return base_path('uploads/documents/'.$name);
    }

    private function present(object $file, string $senderName): array
    {
        return [
            'id' => (int) $file->id,
            'sender_id' => (int) $file->sender_id,
            'sender_role' => $file->sender_role,
            'sender_name' => $senderName,
            'recipient_type' => $file->recipient_type,
            'recipient_id' => $file->recipient_id === null ? null : (int) $file->recipient_id,
            'title' => $file->title,
            'description' => $file->description,
            'original_name' => $file->original_name,
            'mime_type' => $file->mime_type,
            'file_size' => (int) $file->file_size,
            'file_type' => strtoupper(pathinfo($file->original_name, PATHINFO_EXTENSION)),
            'created_at' => $file->created_at,
            'download_url' => url('/api/v1/files/'.$file->id.'/download'),
        ];
    }
}