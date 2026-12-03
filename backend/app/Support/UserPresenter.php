<?php

namespace App\Support;

use App\Models\User;

class UserPresenter
{
    public static function present(User $user): array
    {
        $user->loadMissing('department');

        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'phone' => $user->phone,
            'role' => $user->role,
            'department_id' => $user->department_id,
            'department' => $user->department?->name,
            'department_code' => $user->department?->code,
            'employee_or_student_id' => $user->employee_or_student_id,
            'is_active' => (bool) $user->is_active,
            'is_local_demo' => (bool) $user->is_local_demo,
        ];
    }
}