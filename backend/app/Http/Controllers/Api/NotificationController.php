<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $notifications = DB::table('notifications')
            ->where('user_id', $request->user()->id)
            ->orderByDesc('created_at')
            ->limit(100)
            ->get()
            ->map(fn ($notification) => [
                'id' => (int) $notification->id,
                'title' => $notification->title,
                'title_am' => $notification->title_am,
                'body' => $notification->body,
                'body_am' => $notification->body_am,
                'type' => $notification->type,
                'data' => $notification->data === null ? null : json_decode($notification->data, true),
                'is_read' => (bool) $notification->is_read,
                'created_at' => $notification->created_at,
            ]);

        return response()->json(['data' => $notifications]);
    }

    public function markRead(Request $request, int $id): JsonResponse
    {
        $notification = DB::table('notifications')
            ->where('id', $id)
            ->where('user_id', $request->user()->id)
            ->first();
        abort_if($notification === null, 404, 'Notification not found.');

        DB::table('notifications')->where('id', $id)->update([
            'is_read' => true,
            'updated_at' => now(),
        ]);

        return response()->json(['message' => 'Notification marked as read.']);
    }
}
