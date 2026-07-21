<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Legal\Actions\DeactivateLegalDocumentAction;
use App\Domain\Legal\Models\LegalDocument;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

final class DeactivateLegalDocumentController extends Controller
{
    public function __construct(
        private readonly DeactivateLegalDocumentAction $deactivateLegalDocument,
    ) {}

    public function __invoke(LegalDocument $legalDocument): JsonResponse
    {
        $activeDocument = $this->deactivateLegalDocument->execute($legalDocument);

        return response()->json([
            'data' => [
                'id' => $activeDocument->id,
                'code' => $activeDocument->code,
                'is_active' => true,
            ],
        ]);
    }
}
