<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Symfony\Component\HttpFoundation\StreamedResponse;

class DocumentStorage
{
    public function store(UploadedFile $file, string $storedName): array
    {
        $disk = config('filesystems.documents_disk', 'local');
        $path = Storage::disk($disk)->putFileAs('uploads/documents', $file, $storedName);
        if (! is_string($path)) {
            throw new RuntimeException('The document could not be stored.');
        }

        return ['disk' => $disk, 'path' => $path];
    }

    public function exists(?string $disk, string $path): bool
    {
        return Storage::disk($disk ?: 'legacy_documents')->exists($path);
    }

    public function download(?string $disk, string $path, string $name, string $mimeType): StreamedResponse
    {
        return Storage::disk($disk ?: 'legacy_documents')->download($path, $name, [
            'Content-Type' => $mimeType,
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    public function delete(?string $disk, string $path): void
    {
        Storage::disk($disk ?: 'legacy_documents')->delete($path);
    }
}
