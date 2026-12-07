<!DOCTYPE html>
<html lang="{{ str_replace('_', '-', app()->getLocale()) }}" class="dark">
    <head>
        @include('partials.head')
    </head>
    <body class="min-h-screen bg-zinc-100 text-zinc-900 antialiased dark:bg-zinc-950 dark:text-zinc-100 font-sans">
        <div class="relative flex min-h-svh flex-col items-center justify-center px-4 py-8 sm:px-6">
            <!-- Subtle workstation ambient glow (pure CSS, zero clutter) -->
            <div aria-hidden="true" class="pointer-events-none fixed inset-0 bg-[radial-gradient(ellipse_at_top,rgba(16,185,129,0.08),transparent_55%)] dark:bg-[radial-gradient(ellipse_at_top,rgba(16,185,129,0.10),transparent_55%)]"></div>

            <div class="relative w-full max-w-[420px] space-y-5">
                <!-- Card Container -->
                <div class="rounded-2xl border border-zinc-200 bg-white p-6 shadow-xl shadow-zinc-950/5 dark:border-zinc-800 dark:bg-zinc-900 dark:shadow-black/40 sm:p-8">
                    <!-- Brand Header -->
                    <div class="mb-6 flex items-center justify-between border-b border-zinc-100 pb-5 dark:border-zinc-800/80">
                        <div class="flex items-center gap-3">
                            <span class="flex size-10 items-center justify-center rounded-xl bg-zinc-900 text-white shadow-sm dark:bg-zinc-100 dark:text-zinc-900 p-2">
                                <x-app-logo-icon class="size-6" />
                            </span>
                            <div>
                                <div class="text-sm font-extrabold tracking-tight text-zinc-900 dark:text-zinc-100 leading-tight">
                                    MaPOS
                                </div>
                                <div class="text-[11px] font-mono text-zinc-500 dark:text-zinc-400">
                                    Sistem Kasir &amp; Manajemen Toko
                                </div>
                            </div>
                        </div>
                    </div>

                    <div class="flex flex-col gap-5">
                        {{ $slot }}
                    </div>
                </div>
            </div>
        </div>

        @persist('toast')
            <flux:toast.group>
                <flux:toast />
            </flux:toast.group>
        @endpersist

        @fluxScripts
    </body>
</html>
