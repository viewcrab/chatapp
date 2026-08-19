const fs = require('fs');
const path = require('path');

// ================= 配置项 =================
// 1. 支持配置多个需要读取的文件夹
const SOURCE_DIRS = [
  path.join(__dirname, 'lib'),
  path.join(__dirname, 'macos'),
  path.join(__dirname, 'web'),
  path.join(__dirname, 'windows'),
  path.join(__dirname, 'android'),
  // 你可以继续添加更多文件夹，例如: path.join(__dirname, 'lib')
];

// 额外需要读取的根目录文件（包含环境变量文件）
const ROOT_FILES_TO_INCLUDE = ['.env', '.env.production', 'pubspec.yaml']; 
const OUTPUT_FILE = path.join(__dirname, 'say/index.md');

// 允许读取的代码文件后缀
const ALLOWED_EXTENSIONS = ['.js', '.ts', '.jsx', '.tsx', '.vue', '.css', '.scss', '.html', '.json', '.md', '.swift', '.plist', '.xml', '.kt', '.java', '.dart'];

// ================= 工具函数 =================

// 递归读取文件夹内容的函数
// 增加 baseDir 参数，用于计算相对路径
async function readDirRecursive(dir, baseDir, results = []) {
  const files = await fs.promises.readdir(dir, { withFileTypes: true });

  for (const file of files) {
    const fullPath = path.join(dir, file.name);
    if (file.isDirectory()) {
      await readDirRecursive(fullPath, baseDir, results);
    } else {
      const ext = path.extname(file.name).toLowerCase();
      const isAllowedCodeFile = ALLOWED_EXTENSIONS.includes(ext);

      if (isAllowedCodeFile) {
        try {
          const content = await fs.promises.readFile(fullPath, 'utf-8');
          results.push({
            // 2. 使用传入的 baseDir 来计算相对路径
            path: path.relative(baseDir, fullPath),
            content: content
          });
        } catch (err) {
          console.error(`读取文件失败: ${fullPath}`, err.message);
        }
      }
    }
  }
  return results;
}

// 根据文件后缀提取语言类型
function getLanguage(filePath) {
  const ext = path.extname(filePath).replace('.', '').toLowerCase();
  const langMap = {
    js: 'javascript', ts: 'typescript', jsx: 'jsx', tsx: 'tsx',
    vue: 'vue', css: 'css', scss: 'scss', html: 'html', json: 'json', md: 'markdown',
    env: 'dotenv' 
  };
  return langMap[ext] || ext || 'text';
}

// ================= 主执行函数 =================
async function main() {
  // 3. 过滤掉不存在的目录，并给出提示
  const validDirs = SOURCE_DIRS.filter(dir => {
    const exists = fs.existsSync(dir);
    if (!exists) {
      console.warn(`⚠️ 警告: 找不到文件夹 ${dir}，已跳过。`);
    }
    return exists;
  });

  if (validDirs.length === 0 && ROOT_FILES_TO_INCLUDE.length === 0) {
    console.error('错误: 没有任何有效的源文件夹或环境变量文件，请检查配置。');
    return;
  }

  console.log(`正在读取 ${validDirs.length} 个文件夹及环境变量文件...`);
  
  // 4. 按指定的目录名称进行分组读取
  const groupedFiles = {};
  for (const dir of validDirs) {
    const dirName = path.basename(dir); // 获取文件夹名称，如 'src'
    // 以项目根目录 (__dirname) 作为基准计算相对路径，这样路径会包含 'src/xxx'
    const dirFiles = await readDirRecursive(dir, __dirname); 
    
    if (dirFiles.length > 0) {
      groupedFiles[dirName] = dirFiles;
    }
  }

  // 额外读取根目录下的环境变量文件，归入 "总体" 分组
  const rootFiles = [];
  for (const fileName of ROOT_FILES_TO_INCLUDE) {
    const filePath = path.join(__dirname, fileName); 
    if (fs.existsSync(filePath)) {
      try {
        const content = await fs.promises.readFile(filePath, 'utf-8');
        rootFiles.push({ path: fileName, content: content });
      } catch (err) {
        console.error(`读取环境变量文件失败: ${filePath}`, err.message);
      }
    }
  }
  if (rootFiles.length > 0) {
    groupedFiles['总体'] = rootFiles;
  }

  // 格式化输出内容
  const outputBlocks = [];
  for (const [topDir, files] of Object.entries(groupedFiles)) {
    // # 标题为指定的目录名称
    let block = `# ${topDir}\n`;
    
    for (const file of files) {
      const language = getLanguage(file.path);
      // ## 二级标题为完整相对路径
      block += `## ${file.path}\n内容是：\n\`\`\`${language}\n${file.content}\n\`\`\`\n\n`;
    }
    
    outputBlocks.push(block.trim()); 
  }

  const outputData = outputBlocks.join('\n\n'); 

  // 确保输出目录存在
  const outputDir = path.dirname(OUTPUT_FILE);
  if (!fs.existsSync(outputDir)) {
    await fs.promises.mkdir(outputDir, { recursive: true });
  }

  // 写入到 md 文件
  await fs.promises.writeFile(OUTPUT_FILE, outputData, 'utf-8');
  console.log(`✅ 成功! 共处理 ${Object.values(groupedFiles).flat().length} 个文件，结果已保存至: ${OUTPUT_FILE}`);
}

main().catch(console.error);