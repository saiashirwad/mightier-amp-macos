import type { ForgeConfig } from '@electron-forge/shared-types';
import { MakerDMG } from '@electron-forge/maker-dmg';
import { MakerZIP } from '@electron-forge/maker-zip';
import { WebpackPlugin } from '@electron-forge/plugin-webpack';
import ForkTsCheckerWebpackPlugin from 'fork-ts-checker-webpack-plugin';
import HtmlWebpackPlugin from 'html-webpack-plugin';
import path from 'node:path';
import type { Configuration } from 'webpack';

const rendererCsp = [
  "default-src 'self'",
  "script-src 'self'",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data:",
  "font-src 'self'",
  "connect-src 'self'",
  "object-src 'none'",
  "base-uri 'none'",
  "form-action 'none'",
  "frame-ancestors 'none'"
].join('; ');

const rules: NonNullable<Configuration['module']>['rules'] = [
  {
    test: /native_modules[/\\].+\.node$/,
    use: 'node-loader'
  },
  {
    test: /[/\\]node_modules[/\\].+\.(m?js|node)$/,
    parser: { amd: false },
    use: { loader: '@vercel/webpack-asset-relocator-loader', options: { outputAssetBase: 'native_modules' } }
  },
  {
    test: /\.tsx?$/,
    exclude: /node_modules/,
    use: { loader: 'ts-loader', options: { transpileOnly: true } }
  },
  {
    test: /\.css$/,
    use: ['style-loader', 'css-loader']
  }
];

const mainConfig: Configuration = {
  entry: './src/main/index.ts',
  module: { rules },
  resolve: { extensions: ['.js', '.ts', '.jsx', '.tsx', '.css', '.json'] },
  plugins: [new ForkTsCheckerWebpackPlugin()]
};

const rendererConfig: Configuration = {
  module: { rules },
  resolve: { extensions: ['.js', '.ts', '.jsx', '.tsx', '.css', '.json'] },
  plugins: [
    new ForkTsCheckerWebpackPlugin(),
    new HtmlWebpackPlugin({
      template: path.resolve(__dirname, 'src/renderer/index.html'),
      meta: {
        'Content-Security-Policy': { 'http-equiv': 'Content-Security-Policy', content: rendererCsp }
      }
    })
  ]
};

const config: ForgeConfig = {
  packagerConfig: {
    appBundleId: 'app.mighty.MightierAmp',
    appCategoryType: 'public.app-category.music',
    asar: true
  },
  rebuildConfig: {},
  makers: [new MakerZIP({}, ['darwin']), new MakerDMG({})],
  plugins: [
    new WebpackPlugin({
      mainConfig,
      renderer: {
        config: rendererConfig,
        entryPoints: [
          {
            html: './src/renderer/index.html',
            js: './src/renderer/index.tsx',
            name: 'main_window',
            preload: { js: './src/preload/index.ts' }
          }
        ]
      }
    })
  ]
};

export default config;
