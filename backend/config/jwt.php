<?php

return [
    'secret' => env('JWT_SECRET'),
    'ttl_minutes' => (int) env('JWT_TTL_MINUTES', 10080),
    'issuer' => env('APP_URL', 'http://127.0.0.1:3000'),
];