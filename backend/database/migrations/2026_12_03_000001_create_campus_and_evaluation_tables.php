<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('departments', function (Blueprint $table) {
            $table->id();
            $table->string('name')->unique();
            $table->string('code', 30)->unique();
            $table->timestamps();
        });

        Schema::table('users', function (Blueprint $table) {
            $table->foreign('department_id')->references('id')->on('departments')->nullOnDelete();
        });

        Schema::create('academic_semesters', function (Blueprint $table) {
            $table->id();
            $table->string('academic_year', 20);
            $table->string('semester', 40);
            $table->date('start_date');
            $table->date('end_date');
            $table->unsignedTinyInteger('min_response_threshold')->default(5);
            $table->enum('status', ['draft', 'open', 'closed', 'published'])->default('draft');
            $table->boolean('is_active')->default(false);
            $table->timestamps();
            $table->unique(['academic_year', 'semester']);
        });

        Schema::create('courses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('department_id')->constrained()->cascadeOnDelete();
            $table->string('code', 40)->unique();
            $table->string('name');
            $table->unsignedTinyInteger('credit_hours')->default(3);
            $table->timestamps();
        });

        Schema::create('course_assignments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('instructor_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('course_id')->constrained()->cascadeOnDelete();
            $table->foreignId('academic_semester_id')->constrained()->cascadeOnDelete();
            $table->string('section', 30)->default('A');
            $table->string('batch', 30)->nullable();
            $table->timestamps();
            $table->unique(['instructor_id', 'course_id', 'academic_semester_id', 'section', 'batch'], 'course_assignment_unique');
        });

        Schema::create('student_enrollments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('student_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('course_assignment_id')->constrained()->cascadeOnDelete();
            $table->timestamps();
            $table->unique(['student_id', 'course_assignment_id']);
        });

        Schema::create('criteria_categories', function (Blueprint $table) {
            $table->id();
            $table->string('name')->unique();
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('criteria', function (Blueprint $table) {
            $table->id();
            $table->foreignId('category_id')->constrained('criteria_categories')->cascadeOnDelete();
            $table->text('question');
            $table->text('description')->nullable();
            $table->unsignedTinyInteger('min_rating')->default(1);
            $table->unsignedTinyInteger('max_rating')->default(5);
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('evaluations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('course_assignment_id')->constrained()->cascadeOnDelete();
            $table->text('comment')->nullable();
            $table->timestamp('submitted_at');
            $table->timestamps();
            $table->index(['course_assignment_id', 'submitted_at']);
        });

        Schema::create('evaluation_ratings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('evaluation_id')->constrained()->cascadeOnDelete();
            $table->foreignId('criterion_id')->constrained()->restrictOnDelete();
            $table->unsignedTinyInteger('score');
            $table->text('comment')->nullable();
            $table->timestamps();
            $table->unique(['evaluation_id', 'criterion_id']);
        });

        Schema::create('evaluation_participations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('student_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('course_assignment_id')->constrained()->cascadeOnDelete();
            $table->enum('status', ['submitted'])->default('submitted');
            $table->timestamp('submitted_at');
            $table->unique(['student_id', 'course_assignment_id']);
        });

        Schema::create('shared_files', function (Blueprint $table) {
            $table->id();
            $table->foreignId('sender_id')->constrained('users')->cascadeOnDelete();
            $table->string('sender_role', 30);
            $table->enum('recipient_type', ['admin', 'student', 'department', 'all_students']);
            $table->unsignedBigInteger('recipient_id')->nullable()->index();
            $table->string('title', 200);
            $table->text('description')->nullable();
            $table->string('original_name', 255);
            $table->string('stored_path', 500)->unique();
            $table->string('mime_type', 150);
            $table->unsignedBigInteger('file_size');
            $table->timestamp('created_at')->useCurrent();
            $table->index(['recipient_type', 'recipient_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('shared_files');
        Schema::dropIfExists('evaluation_participations');
        Schema::dropIfExists('evaluation_ratings');
        Schema::dropIfExists('evaluations');
        Schema::dropIfExists('criteria');
        Schema::dropIfExists('criteria_categories');
        Schema::dropIfExists('student_enrollments');
        Schema::dropIfExists('course_assignments');
        Schema::dropIfExists('courses');
        Schema::dropIfExists('academic_semesters');
        Schema::table('users', function (Blueprint $table) {
            $table->dropForeign(['department_id']);
        });
        Schema::dropIfExists('departments');
    }
};