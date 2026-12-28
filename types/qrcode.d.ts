declare module 'qrcode' {
  export interface QRCodeToDataURLOptions {
    errorCorrectionLevel?: string
    type?: string
    quality?: number
    margin?: number
    color?: {
      dark?: string
      light?: string
    }
    width?: number
    version?: number
    rendererOpts?: Record<string, unknown>
  }

  export function toDataURL(text: string, options?: QRCodeToDataURLOptions): Promise<string>
  export function toString(text: string, options?: QRCodeToDataURLOptions): Promise<string>
}
