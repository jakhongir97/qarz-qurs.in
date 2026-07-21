<?php

use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('private-test.{userId}', function ($user, int $userId) {
    return (int) $user->id === $userId;
});

Broadcast::channel('App.Models.User.{id}', function ($user, $id) {
    return (int) $user->id === (int) $id;
});
