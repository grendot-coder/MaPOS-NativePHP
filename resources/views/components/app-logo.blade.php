@props([
    'sidebar' => false,
])

<a {{ $attributes->class(['flex h-10 min-w-0 items-center px-2 text-base font-extrabold tracking-tight text-zinc-900 dark:text-zinc-100 truncate']) }} data-flux-sidebar-brand>
    {{ config('app.name', 'MaPOS') }}
</a>
