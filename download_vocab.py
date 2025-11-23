#!/usr/bin/env python3
"""
Download BERT vocabulary file for all-MiniLM-L6-v2 model
"""

import os
import requests

def download_vocab():
    """Download vocab.txt from Hugging Face"""
    url = "https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/resolve/main/vocab.txt"
    
    print("Downloading vocabulary file...")
    response = requests.get(url, allow_redirects=True)
    
    if response.status_code == 200:
        output_path = "Memorix/Utils/Semantic Similarity/Resources/vocab.txt"
        os.makedirs(os.path.dirname(output_path), exist_ok=True)
        
        with open(output_path, 'w', encoding='utf-8') as f:
            f.write(response.text)
        
        print(f"✓ Vocabulary file downloaded to {output_path}")
        print(f"Vocabulary size: {len(response.text.splitlines())} tokens")
        return True
    else:
        print(f"Error downloading vocabulary: {response.status_code}")
        return False

if __name__ == "__main__":
    try:
        import requests
        download_vocab()
    except ImportError:
        print("Error: 'requests' library not found. Install with: pip install requests")
        print("Alternatively, manually download vocab.txt from:")
        print("https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/resolve/main/vocab.txt")

