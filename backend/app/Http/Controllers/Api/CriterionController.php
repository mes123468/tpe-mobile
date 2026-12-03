<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CriterionController extends Controller
{
    public function index(): JsonResponse
    {
        $categories = DB::table('criteria_categories')->where('is_active', true)
            ->orderBy('sort_order')->orderBy('id')->get()->map(function ($category) {
                $category->criteria = DB::table('criteria')->where('category_id', $category->id)
                    ->where('is_active', true)->orderBy('sort_order')->orderBy('id')->get();

                return $category;
            });

        return response()->json(['data' => $categories]);
    }

    public function categories(): JsonResponse
    {
        return response()->json(['data' => DB::table('criteria_categories')->orderBy('sort_order')->orderBy('id')->get()]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'category_id' => ['required', 'integer', 'exists:criteria_categories,id'],
            'question' => ['required', 'string', 'max:2000'],
            'description' => ['nullable', 'string', 'max:2000'],
            'min_rating' => ['sometimes', 'integer', 'between:1,5'],
            'max_rating' => ['sometimes', 'integer', 'between:1,5', 'gte:min_rating'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);
        $id = DB::table('criteria')->insertGetId($data + ['is_active' => true, 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('criteria')->find($id)], 201);
    }

    public function storeCategory(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:criteria_categories,name'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);
        $id = DB::table('criteria_categories')->insertGetId($data + ['is_active' => true, 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['data' => DB::table('criteria_categories')->find($id)], 201);
    }

    public function updateCategory(Request $request, int $id): JsonResponse
    {
        $category = DB::table('criteria_categories')->find($id);
        abort_if($category === null, 404, 'Category not found.');
        $data = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:150', 'unique:criteria_categories,name,'.$id],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
            'is_active' => ['sometimes', 'boolean'],
        ]);
        DB::table('criteria_categories')->where('id', $id)->update($data + ['updated_at' => now()]);

        return response()->json(['data' => DB::table('criteria_categories')->find($id)]);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        abort_if(DB::table('criteria')->where('id', $id)->doesntExist(), 404, 'Criterion not found.');
        $data = $request->validate([
            'category_id' => ['sometimes', 'integer', 'exists:criteria_categories,id'],
            'question' => ['sometimes', 'required', 'string', 'max:2000'],
            'description' => ['nullable', 'string', 'max:2000'],
            'min_rating' => ['sometimes', 'integer', 'between:1,5'],
            'max_rating' => ['sometimes', 'integer', 'between:1,5'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
            'is_active' => ['sometimes', 'boolean'],
        ]);
        DB::table('criteria')->where('id', $id)->update($data + ['updated_at' => now()]);

        return response()->json(['data' => DB::table('criteria')->find($id)]);
    }
}