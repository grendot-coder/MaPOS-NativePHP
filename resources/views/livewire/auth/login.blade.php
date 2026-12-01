<x-layouts::auth :title="__('Log in')">
    <div class="flex flex-col gap-5">
        <div class="space-y-1">
            <h1 class="text-xl font-bold tracking-tight text-zinc-900 dark:text-zinc-100">
                Masuk ke Sistem
            </h1>
            <p class="text-xs text-zinc-500 dark:text-zinc-400 leading-relaxed">
                Login menggunakan akun kasir atau administrator.
            </p>
        </div>

        <!-- Session Status -->
        <x-auth-session-status class="text-center" :status="session('status')" />

        <form
            method="POST"
            action="{{ route('login.store') }}"
            x-data="{ submitting: false }"
            @submit="submitting = true"
            class="flex flex-col gap-4">
            @csrf

            <!-- Email Address -->
            <flux:input
                name="email"
                :label="__('Email')"
                :value="old('email')"
                type="email"
                icon="envelope"
                required
                autofocus
                autocomplete="email"
                placeholder="kasir@mapos.test" />

            <!-- Password -->
            <flux:input
                name="password"
                :label="__('Password')"
                type="password"
                icon="lock-closed"
                required
                autocomplete="current-password"
                :placeholder="__('Password')"
                viewable />

            <!-- Remember Me -->
            <div class="pt-0.5">
                <flux:checkbox name="remember" :label="__('Remember me')" :checked="old('remember')" />
            </div>

            <div class="pt-2">
                <button
                    type="submit"
                    data-test="login-button"
                    :disabled="submitting"
                    class="inline-flex h-10 w-full cursor-pointer items-center justify-center gap-2 rounded-lg bg-emerald-600 px-4 text-sm font-semibold text-white shadow-sm transition-colors duration-150 hover:bg-emerald-700 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-emerald-500 focus-visible:ring-offset-2 focus-visible:ring-offset-white dark:focus-visible:ring-offset-zinc-900 disabled:cursor-not-allowed disabled:opacity-60">
                    <svg :class="{ 'hidden': !submitting }" class="hidden size-4 animate-spin" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                        <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                        <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v8H4z"></path>
                    </svg>
                    <span :class="{ 'hidden': submitting }">Log in</span>
                    <span :class="{ 'hidden': !submitting }" class="hidden">Memverifikasi...</span>
                </button>
            </div>
        </form>
    </div>
</x-layouts::auth>