/*
 * org.orbylis.OnlineAccounts.Scopes: what a Google account lets apps use. SPDX-License-Identifier: LGPL-2.0-or-later
 */
[DBus (name = "org.orbylis.OnlineAccounts.Scopes")]
public interface OnlineAccounts.GoogleScopes : Object {
    public abstract async void get_scopes (out string[] granted, out string[] missing) throws Error;
    /* Takes back what was allowed after signing in */
    public abstract async void revoke () throws Error;
}
