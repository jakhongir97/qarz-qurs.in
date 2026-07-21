<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs;

use App\Domain\Pairs\Actions\GetOrCreatePairAction;
use App\Domain\Pairs\Actions\ShowPairAction;
use App\Domain\Users\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use App\Http\Controllers\Controller;

class GetOrCreatePairController extends Controller
{
    public function __construct(
        private readonly GetOrCreatePairAction $action,
        private readonly ShowPairAction $showAction,
    ) {
    }

    public function __invoke(Request $request, User $user): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();
        $otherId = (int) $user->getKey();

        if ($actorId === $otherId) {
            return response()->json([
                'message' => 'Cannot create a pair with yourself.',
            ], 422);
        }

        $pair = $this->action->execute($actorId, $otherId);

        $payload = $this->showAction->execute($actorId, $pair);

        return response()->json(['pair' => $payload]);
    }
}
