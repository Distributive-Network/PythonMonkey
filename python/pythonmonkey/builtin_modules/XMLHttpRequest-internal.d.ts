/**
 * @file    XMLHttpRequest-internal.d.ts
 * @brief   TypeScript type declarations for the internal XMLHttpRequest helpers
 * @author  Tom Tang <xmader@distributive.network>
 * @date    August 2023
 * 
 * @copyright Copyright (c) 2023 Distributive Corp.
 */

/**
 * `processResponse` callback's argument type
 */
export declare interface XHRResponse {
  /** Response URL */
  url: string;
  /** HTTP status */
  status: number;
  /** HTTP status message */
  statusText: string;
  /** The `Content-Type` header value */
  contentLength: number;
  /** Implementation of the `xhr.getResponseHeader` method */
  getResponseHeader(name: string): string | undefined;
  /** Implementation of the `xhr.getAllResponseHeaders` method */
  getAllResponseHeaders(): string;
  /** Implementation of the `xhr.abort` method */
  abort(): void;
}

/**
 * Send request
 */
export declare function request(
  method: string,
  url: string,
  headers: Record<string, string>,
  body: string | Uint8Array,
  timeoutMs: number,
  // callbacks for request body progress
  processRequestBodyChunkLength: (bytesLength: number) => void,
  processRequestEndOfBody: () => void,
  // callbacks for response progress
  processResponse: (response: XHRResponse) => void,
  processBodyChunk: (bytes: Uint8Array) => void,
  processEndOfBody: () => void,
  // callbacks for known exceptions
  onTimeoutError: (err: Error) => void,
  onNetworkError: (err: Error) => void,
  // the debug logging function
  /** See `pm.bootstrap.require("debug")` */
  debug: (selector: string) => ((...args: string[]) => void),
): Promise<void>;

/**
 * Start `request()` without keeping the program running; `requestRef()` makes it do so.
 * Takes `request()`'s arguments followed by a callback for the error the request throws, if any.
 * @returns the request's id
 */
export declare function requestStart(
  ...args: [...Parameters<typeof request>, (err: Error) => void]
): number;

/**
 * Keep the program running until the request completes or `requestUnref()` is called.
 * @returns a Promise that is pending work until then; null if the request is already ref'd or done
 */
export declare function requestRef(requestId: number): Promise<void> | null;

/**
 * Stop the request from keeping the program running.
 */
export declare function requestUnref(requestId: number): void;

/**
 * Cancel the request, whether or not its response has started.
 */
export declare function requestAbort(requestId: number): void;

/**
 * Decode data using the codec registered for encoding.
 */
export declare function decodeStr(data: Uint8Array, encoding?: string): string;
