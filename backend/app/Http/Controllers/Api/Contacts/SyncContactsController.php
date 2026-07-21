<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Contacts;

use App\Domain\Contacts\Actions\SyncContactsAction;
use App\Domain\Contacts\Support\ContactPhoneNormalizer;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class SyncContactsController extends Controller
{
    public function __invoke(Request $request, SyncContactsAction $action): JsonResponse
    {
        $validated = $request->validate([
            'phones' => ['required', 'array', 'max:500'],
            'phones.*' => [
                'bail',
                'required',
                'string',
                'max:32',
                static function (string $attribute, mixed $value, \Closure $fail): void {
                    if (ContactPhoneNormalizer::normalize($value) === null) {
                        $fail("The {$attribute} field must be a valid Uzbekistan phone number.");
                    }
                },
            ],
        ]);

        $action->execute(
            ownerId: $request->user()->id,
            phones: $validated['phones']
        );

        return response()->json([
            'status' => 'ok',
        ]);
    }
}
