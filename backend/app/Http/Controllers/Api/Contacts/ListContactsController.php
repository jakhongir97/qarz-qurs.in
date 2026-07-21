<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Contacts;

use App\Domain\Contacts\Actions\ListContactsAction;
use App\Domain\Contacts\Models\ContactLink;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

final class ListContactsController extends Controller
{
    public function __invoke(Request $request, ListContactsAction $action): JsonResponse
    {
        $links = $action->execute((int) $request->user()->id);

        $contacts = $links->map(static fn (ContactLink $link) => [
            'id' => $link->contactUser->id,
            'first_name' => $link->contactUser->first_name,
            'last_name' => $link->contactUser->last_name,
            'phone' => $link->contactUser->phone,
        ]);

        return response()->json([
            'data' => $contacts,
            'total' => $contacts->count(),
        ]);
    }
}
