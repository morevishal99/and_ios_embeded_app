const fs = require('fs');
const path = require('path');

const targetFile = path.join(
  __dirname,
  '..',
  'node_modules',
  'react-native',
  'ReactAndroid',
  'src',
  'main',
  'java',
  'com',
  'facebook',
  'react',
  'modules',
  'network',
  'TLSSocketFactory.java'
);

if (fs.existsSync(targetFile)) {
  let content = fs.readFileSync(targetFile, 'utf8');
  let updated = content
    .replace(
      'SSLContext.getInstance("TLS")',
      'SSLContext.getInstance("TLSv1.2")'
    )
    .replace(
      'new String[] {"TLSv1", "TLSv1.1", "TLSv1.2"}',
      'new String[] {"TLSv1.2", "TLSv1.3"}'
    );

  if (updated !== content) {
    fs.writeFileSync(targetFile, updated, 'utf8');
    console.log('✓ Patched React Native TLSSocketFactory.java to TLS 1.2 / 1.3 only.');
  } else {
    console.log('✓ React Native TLSSocketFactory.java is already patched.');
  }
}
