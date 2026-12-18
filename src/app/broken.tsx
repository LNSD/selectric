// Disposable: the bundler cannot resolve this asset.
const missing = require('../../assets/does-not-exist.png');
export default function Broken() { return missing; }
