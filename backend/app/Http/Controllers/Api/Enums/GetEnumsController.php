<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Enums;

use App\Domain\Shared\Actions\GetEnumsAction;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

class GetEnumsController extends Controller
{
    public function __invoke(GetEnumsAction $action): JsonResponse
    {
        return response()->json($action->execute());
    }
}
