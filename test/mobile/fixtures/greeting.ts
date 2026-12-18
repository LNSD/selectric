/** A plain module, not a service, that the inbox fixture imports; a test replaces it with `vi.mock`. */
export const greeting = () => 'Good morning';
