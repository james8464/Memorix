#!/usr/bin/env python3
"""
Convert all-MiniLM-L6-v2 embedding model to Core ML format
This script downloads the model from Hugging Face and converts it to .mlmodel format
"""

import os
import sys
from sentence_transformers import SentenceTransformer
import coremltools as ct

def convert_model():
    """Download and convert all-MiniLM-L6-v2 to Core ML format"""
    
    print("Downloading all-MiniLM-L6-v2 model from Hugging Face...")
    model = SentenceTransformer('all-MiniLM-L6-v2')
    
    print("Model downloaded successfully!")
    print(f"Model max sequence length: {model.max_seq_length}")
    print(f"Model embedding dimension: {model.get_sentence_embedding_dimension()}")
    
    # Create sample input for tracing
    print("\nCreating sample input for conversion...")
    sample_text = "This is a sample sentence for model conversion."
    
    # Convert using the transformers library directly
    print("\nConverting full sentence transformer model...")
    
    try:
        from transformers import AutoModel, AutoTokenizer
        import torch
        import torch.nn as nn
        
        model_name = "sentence-transformers/all-MiniLM-L6-v2"
        print(f"Loading {model_name} with transformers...")
        
        tokenizer = AutoTokenizer.from_pretrained(model_name)
        pytorch_model = AutoModel.from_pretrained(model_name)
        pytorch_model.eval()
        
        # Create a wrapper that includes mean pooling (what sentence-transformers does)
        class SentenceEmbeddingModel(nn.Module):
            def __init__(self, base_model):
                super().__init__()
                self.base_model = base_model
                
            def forward(self, input_ids, attention_mask):
                outputs = self.base_model(input_ids=input_ids, attention_mask=attention_mask)
                # Mean pooling over token embeddings
                embeddings = outputs.last_hidden_state
                attention_mask_expanded = attention_mask.unsqueeze(-1).expand(embeddings.size()).float()
                sum_embeddings = torch.sum(embeddings * attention_mask_expanded, 1)
                sum_mask = torch.clamp(attention_mask_expanded.sum(1), min=1e-9)
                mean_pooled = sum_embeddings / sum_mask
                # Normalize
                mean_pooled = mean_pooled / torch.norm(mean_pooled, p=2, dim=1, keepdim=True)
                return mean_pooled
        
        wrapper_model = SentenceEmbeddingModel(pytorch_model)
        wrapper_model.eval()
        
        # Create sample input for tracing (use CPU to avoid MPS issues)
        sample_text = "This is a sample sentence."
        encoded = tokenizer(sample_text, padding="max_length", truncation=True, max_length=256, return_tensors="pt")
        # Move to CPU for tracing
        encoded['input_ids'] = encoded['input_ids'].cpu()
        encoded['attention_mask'] = encoded['attention_mask'].cpu()
        wrapper_model = wrapper_model.cpu()
        
        # Trace the model
        print("Tracing model with sample input...")
        with torch.no_grad():
            traced_model = torch.jit.trace(wrapper_model, (encoded['input_ids'], encoded['attention_mask']))
        
        # Convert to Core ML
        print("Converting to Core ML format...")
        import numpy as np
        coreml_model = ct.convert(
            traced_model,
            source="pytorch",
            inputs=[
                ct.TensorType(
                    name="input_ids",
                    shape=(1, 256),
                    dtype=np.int32
                ),
                ct.TensorType(
                    name="attention_mask",
                    shape=(1, 256),
                    dtype=np.int32
                )
            ],
            minimum_deployment_target=ct.target.macOS15,
            compute_units=ct.ComputeUnit.ALL
        )
        
        # Add metadata
        coreml_model.author = "Memorix"
        coreml_model.short_description = "all-MiniLM-L6-v2 embedding model for semantic similarity"
        coreml_model.version = "1.0"
        
        # Save the model (ML Program format uses .mlpackage)
        output_path = "Memorix/Utils/Semantic Similarity/Resources/all-MiniLM-L6-v2.mlpackage"
        print(f"\nSaving model to {output_path}...")
        coreml_model.save(output_path)
        
        # Calculate size (mlpackage is a directory)
        total_size = 0
        for dirpath, dirnames, filenames in os.walk(output_path):
            for filename in filenames:
                filepath = os.path.join(dirpath, filename)
                total_size += os.path.getsize(filepath)
        
        print(f"\n✓ Model successfully converted and saved to {output_path}")
        print(f"Model size: {total_size / (1024*1024):.2f} MB")
        
        return True
        
    except Exception as e:
        print(f"\nError during conversion: {e}")
        print("\nTrying alternative approach with sentence-transformers wrapper...")
        
        # Alternative: Create a simple wrapper that uses the sentence transformer
        # For now, let's create a simpler conversion approach
        try:
            # Use the sentence transformer's encode method and create a Core ML wrapper
            import torch
            import torch.nn as nn
            
            class EmbeddingWrapper(nn.Module):
                def __init__(self, sentence_model):
                    super().__init__()
                    self.model = sentence_model[0].auto_model
                    
                def forward(self, input_ids, attention_mask):
                    outputs = self.model(input_ids=input_ids, attention_mask=attention_mask)
                    # Mean pooling
                    embeddings = outputs.last_hidden_state
                    attention_mask_expanded = attention_mask.unsqueeze(-1).expand(embeddings.size()).float()
                    sum_embeddings = torch.sum(embeddings * attention_mask_expanded, 1)
                    sum_mask = torch.clamp(attention_mask_expanded.sum(1), min=1e-9)
                    mean_pooled = sum_embeddings / sum_mask
                    return mean_pooled
            
            wrapper = EmbeddingWrapper(model)
            wrapper.eval()
            
            # Create sample inputs (use CPU)
            sample_texts = ["This is a test sentence."]
            encoded = model.tokenizer(sample_texts, padding="max_length", truncation=True, max_length=256, return_tensors="pt")
            encoded['input_ids'] = encoded['input_ids'].cpu()
            encoded['attention_mask'] = encoded['attention_mask'].cpu()
            wrapper = wrapper.cpu()
            
            # Trace the model
            with torch.no_grad():
                traced = torch.jit.trace(wrapper, (encoded['input_ids'], encoded['attention_mask']))
            
            # Convert to Core ML
            import numpy as np
            coreml_model = ct.convert(
                traced,
                source="pytorch",
                inputs=[
                    ct.TensorType(name="input_ids", shape=(1, 256), dtype=np.int32),
                    ct.TensorType(name="attention_mask", shape=(1, 256), dtype=np.int32)
                ],
                minimum_deployment_target=ct.target.macOS15,
                compute_units=ct.ComputeUnit.ALL
            )
            
            # Add metadata
            coreml_model.author = "Memorix"
            coreml_model.short_description = "all-MiniLM-L6-v2 embedding model for semantic similarity"
            coreml_model.version = "1.0"
            
            # Save (ML Program format uses .mlpackage)
            output_path = "Memorix/Utils/Semantic Similarity/Resources/all-MiniLM-L6-v2.mlpackage"
            print(f"\nSaving model to {output_path}...")
            coreml_model.save(output_path)
            
            # Calculate size (mlpackage is a directory)
            total_size = 0
            for dirpath, dirnames, filenames in os.walk(output_path):
                for filename in filenames:
                    filepath = os.path.join(dirpath, filename)
                    total_size += os.path.getsize(filepath)
            
            print(f"\n✓ Model successfully converted and saved to {output_path}")
            print(f"Model size: {total_size / (1024*1024):.2f} MB")
            
            return True
            
        except Exception as e2:
            print(f"\nAlternative approach also failed: {e2}")
            import traceback
            traceback.print_exc()
            return False

if __name__ == "__main__":
    print("=" * 60)
    print("Core ML Model Conversion Script")
    print("Model: all-MiniLM-L6-v2")
    print("=" * 60)
    print()
    
    success = convert_model()
    
    if success:
        print("\n" + "=" * 60)
        print("Conversion completed successfully!")
        print("=" * 60)
        sys.exit(0)
    else:
        print("\n" + "=" * 60)
        print("Conversion failed. Please check the error messages above.")
        print("=" * 60)
        sys.exit(1)

