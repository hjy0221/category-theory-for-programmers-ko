{-# LANGUAGE OverloadedStrings #-}
import Hakyll
import Data.List (sortOn)
import Text.Pandoc.Options (WriterOptions(..), HTMLMathMethod(..))

main :: IO ()
main = hakyll $ do
  match "templates/*" $ compile templateBodyCompiler
  match "images/**" $ route idRoute >> compile copyFileCompiler
  match "css/*" $ route idRoute >> compile compressCssCompiler
  match "chapters/*.md" $ do
    route $ setExtension "html"
    compile $ pandocCompilerWith defaultHakyllReaderOptions
                (defaultHakyllWriterOptions { writerHTMLMathMethod = MathJax "" })
      >>= loadAndApplyTemplate "templates/default.html" defaultContext
      >>= relativizeUrls
  match "index.md" $ do
    route $ setExtension "html"
    compile $ pandocCompiler
      >>= loadAndApplyTemplate "templates/default.html" defaultContext
      >>= relativizeUrls
